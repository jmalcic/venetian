# frozen_string_literal: true

require "bundler"
require "digest"
require "pathname"
require "prism"
require "rubygems/package"
require "rubygems/remote_fetcher"
require "tmpdir"
require "uri"
require "zlib"

module Tasks
  class LockedGem # :nodoc: all
    Downloader = Struct.new(:locked_spec, :dir, keyword_init: true) do
      def initialize(...)
        super
        ensure_locked_checksum
      end

      def downloaded_gem_path
        @downloaded_gem_path ||= Gem::RemoteFetcher.fetcher.download(gem_spec, source_uri, dir).tap do |path|
          unless (digest = Digest::SHA256.file(path).hexdigest) == locked_checksum
            raise "Checksum mismatch for #{full_name}: expected #{locked_checksum}, got #{digest}"
          end
        end
      end

      def package
        @package ||= Gem::Package.new(downloaded_gem_path).tap do |package|
          package.verify

          unless package.spec.full_name == full_name
            raise "#{downloaded_gem_path} contains #{package.spec.full_name}, not #{full_name}"
          end
        end
      end

      def fetch_source_file(path)
        SourceFile.new(path, read_entry(path) || raise("#{path} isn't in #{full_name}"))
      end

      def read_entry(path)
        package.gem.with_read_io do |io|
          Gem::Package::TarReader.new(io).seek("data.tar.gz") do |data|
            Zlib::GzipReader.wrap(data) { |gzip| Gem::Package::TarReader.new(gzip).seek(path, &:read) }
          end
        end
      end

      def gem_spec
        Gem::Specification.new do |spec|
          spec.name = locked_spec.name
          spec.version = locked_spec.version
          spec.platform = locked_spec.platform
        end
      end

      def source_uri
        locked_spec.source.remotes.first.to_s.tap do |uri|
          raise ArgumentError, "Refusing to fetch #{full_name} from #{uri}" unless URI(uri).is_a?(URI::HTTPS)
        end
      end

      def ensure_locked_checksum
        raise "No SHA-256 checksum for #{full_name} in lockfile" unless locked_checksum
      end

      def locked_checksum
        @locked_checksum ||= locked_spec.source.checksum_store.to_lock(locked_spec)[/\bsha256=(\h{64})/, 1]
      end

      def full_name
        locked_spec.full_name
      end
    end

    class SourceFile
      class Node
        attr_reader :node, :names

        def initialize(node, extract: nil, names: [])
          @node = node && extract ? node.public_send(extract) : node
          @names = names
          super()
        end

        def module_body(name)
          find(Prism::ModuleNode, name, extract: :body) do |child|
            child.constant_path.is_a?(Prism::ConstantReadNode) && child.constant_path.name == name
          end
        end

        def constant_value(name)
          find(Prism::ConstantWriteNode, name, extract: :value) { |child| child.name == name }
        end

        def missing?
          node.nil?
        end

        def string?
          node.is_a?(Prism::StringNode)
        end

        def unescaped
          node.unescaped
        end

        def qualified_name
          names.join("::")
        end

        private

        def find(type, name, extract: nil)
          statements.find { |child| child.is_a?(type) && yield(child) }
                    .then { |child| Node.new(child, extract:, names: [*names, name]) }
        end

        def statements
          case node
          when Prism::ProgramNode then node.statements.body
          when Prism::StatementsNode then node.body
          else []
          end
        end
      end

      attr_reader :path, :source

      def initialize(path, source)
        @path = path
        @source = source
        super()
      end

      def parse
        @parse ||= Prism.parse(source).then do |result|
          raise "#{path} doesn't parse" unless result.success?

          Node.new(result.value)
        end
      end

      def dig(*namespace)
        namespace.reduce(parse) { |node, name| node.module_body(name) }
      end

      def string_constant(*namespace, constant)
        dig(*namespace).constant_value(constant).then do |value|
          raise "#{value.qualified_name} isn't in #{path}" if value.missing?
          raise "#{value.qualified_name} isn't a string literal in #{path}" unless value.string?

          value.unescaped
        end
      end
    end

    attr_reader :name, :lockfile

    def initialize(name, lockfile: Bundler.default_lockfile)
      @name = name
      @lockfile = Pathname(lockfile)
      super()
    end

    def version
      locked_spec.version
    end

    def read(path)
      Dir.mktmpdir do |dir|
        Downloader.new(locked_spec:, dir:).fetch_source_file(path)
      end
    end

    private

    def locked_spec
      @locked_spec ||= locked_specs.then do |specs|
        raise "#{name} isn't in #{lockfile}" if specs.empty?
        raise "#{name} is locked more than once in #{lockfile}" if specs.size > 1

        specs.first
      end
    end

    def locked_specs
      Bundler::LockfileParser.new(Bundler.read_file(lockfile)).specs.select { |spec| spec.name == name }
    end
  end
end
