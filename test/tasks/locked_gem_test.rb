# frozen_string_literal: true

require "test_helper"
require_relative "../../rakelib/tasks/locked_gem"

module Tasks
  class LockedGemTest < Minitest::Test
    VERSION_DIR = "lib/playwright"
    VERSION_FILE = "version.rb"
    VERSION_PATH = "#{VERSION_DIR}/#{VERSION_FILE}".freeze
    VERSION_SOURCE = <<~RUBY
      # frozen_string_literal: true

      module Playwright
        VERSION = '1.2.3'
        COMPATIBLE_PLAYWRIGHT_VERSION = '1.2.4'
      end
    RUBY
    NESTED_SOURCE = <<~RUBY
      module Playwright
        module Driver
          VERSION = '1.2.5'
        end
      end
    RUBY
    LOCKFILE = <<~LOCK
      GEM
        remote: %<remote>s
        specs:
          playwright-ruby-client (1.2.3)

      PLATFORMS
        ruby

      DEPENDENCIES
        playwright-ruby-client
      %<checksums>s
      BUNDLED WITH
        4.0.12
    LOCK
    CHECKSUMS = <<~LOCK
      CHECKSUMS
        playwright-ruby-client (1.2.3) sha256=%<checksum>s
    LOCK

    class FetcherMock < Minitest::Mock
      def initialize
        super(Gem::RemoteFetcher.fetcher)
      end

      def expect_download(package)
        expect :download, package.to_path do |spec, uri, dir|
          spec.full_name == "playwright-ruby-client-1.2.3" && uri == "https://rubygems.org/" && Dir.exist?(dir)
        end
      end
    end

    module Reading
      module Tests
        extend ActiveSupport::Concern

        included do
          test "read downloads the locked gem from its source and returns the file" do
            @fetcher_mock.expect_download(@package)
            with_stubbed_fetcher do
              @locked_gem.read(VERSION_PATH).then do |file|
                assert_equal VERSION_PATH, file.path
                assert_equal VERSION_SOURCE, file.source
              end
            end

            assert_mock @fetcher_mock
          end

          test "version is the locked version" do
            assert_equal Gem::Version.new("1.2.3"), @locked_gem.version
          end

          test "read raises when the file isn't in the package" do
            @fetcher_mock.expect_download(@package)

            with_stubbed_fetcher do
              assert_raises RuntimeError, match: %r{lib/missing.rb isn't in playwright-ruby-client-1.2.3} do
                @locked_gem.read("lib/missing.rb")
              end
            end
            assert_mock @fetcher_mock
          end
        end
      end
    end

    module Parsing
      module Tests
        extend ActiveSupport::Concern

        included do
          test "string constant is the value of the constant in its module" do
            assert_equal "1.2.4",
                         LockedGem::SourceFile.new(VERSION_PATH, VERSION_SOURCE)
                                              .string_constant(:Playwright, :COMPATIBLE_PLAYWRIGHT_VERSION)
          end

          test "string constant raises when the constant isn't a string literal" do
            assert_raises RuntimeError, match: /Playwright::COMPATIBLE_PLAYWRIGHT_VERSION isn't a string literal/ do
              LockedGem::SourceFile.new(VERSION_PATH, VERSION_SOURCE.sub("'1.2.4'", "\"1.2.\#{4}\""))
                                   .string_constant(:Playwright, :COMPATIBLE_PLAYWRIGHT_VERSION)
            end
          end

          test "string constant raises when the constant is missing" do
            assert_raises RuntimeError, match: %r{Playwright::MISSING isn't in lib/playwright/version.rb} do
              LockedGem::SourceFile.new(VERSION_PATH, VERSION_SOURCE).string_constant(:Playwright, :MISSING)
            end
          end

          test "string constant raises when the module is missing" do
            assert_raises RuntimeError, match: %r{Missing::VERSION isn't in lib/playwright/version.rb} do
              LockedGem::SourceFile.new(VERSION_PATH, VERSION_SOURCE).string_constant(:Missing, :VERSION)
            end
          end

          test "parse raises when the file doesn't parse" do
            assert_raises RuntimeError, match: %r{lib/playwright/version.rb doesn't parse} do
              LockedGem::SourceFile.new(VERSION_PATH, "module Playwright\n").parse
            end
          end

          test "parse parses the source once" do
            LockedGem::SourceFile.new(VERSION_PATH, VERSION_SOURCE).then do |file|
              assert_same file.parse, file.parse
            end
          end

          test "parse wraps the program in a node" do
            assert_kind_of Prism::ProgramNode, LockedGem::SourceFile.new(VERSION_PATH, VERSION_SOURCE).parse.node
          end

          test "string constant looks in nested modules" do
            assert_equal "1.2.5",
                         LockedGem::SourceFile.new(VERSION_PATH, NESTED_SOURCE)
                                              .string_constant(:Playwright, :Driver, :VERSION)
          end

          test "string constant without a namespace looks at the top level" do
            assert_equal "1.2.5",
                         LockedGem::SourceFile.new(VERSION_PATH, "VERSION = '1.2.5'\n").string_constant(:VERSION)
          end

          test "string constant only looks in the given module, not nested ones" do
            assert_raises RuntimeError, match: %r{Playwright::VERSION isn't in lib/playwright/version.rb} do
              LockedGem::SourceFile.new(VERSION_PATH, NESTED_SOURCE).string_constant(:Playwright, :VERSION)
            end
          end
        end
      end
    end

    module Verification
      class DisabledFetcher < SimpleDelegator
        def initialize
          super(Gem::RemoteFetcher.fetcher)
        end

        def download(*)
          raise Minitest::Assertion, "Not expecting a download"
        end
      end

      module Tests
        extend ActiveSupport::Concern

        included do
          test "read raises when the download doesn't match the lockfile checksum" do
            @lockfile.write generate_lockfile(checksum: Digest::SHA256.hexdigest("something else"))
            @fetcher_mock.expect_download(@package)

            with_stubbed_fetcher do
              assert_raises RuntimeError, match: /Checksum mismatch for playwright-ruby-client-1.2.3/ do
                @locked_gem.read(VERSION_PATH)
              end
            end
            assert_mock @fetcher_mock
          end

          test "read raises when the package's own checksums don't match its contents" do
            write_tar_to @tmpdir.join("mixed.gem"),
                         **tar_entries_in(@package),
                         **tar_entries_in(build_gem(VERSION_SOURCE.sub("1.2.4", "9.9.9"))).slice("checksums.yaml.gz")
            @package = @tmpdir.join("mixed.gem")
            @lockfile.write generate_lockfile
            @fetcher_mock.expect_download(@package)

            with_stubbed_fetcher do
              assert_raises Gem::Package::FormatError, match: /checksum mismatch for data.tar.gz/ do
                @locked_gem.read(VERSION_PATH)
              end
            end
            assert_mock @fetcher_mock
          end

          test "read raises when the package is a different gem" do
            @package = build_gem(VERSION_SOURCE, version: "9.9.9")
            @lockfile.write generate_lockfile
            @fetcher_mock.expect_download(@package)

            with_stubbed_fetcher do
              assert_raises RuntimeError, match: /contains playwright-ruby-client-9.9.9, not .*-1.2.3/ do
                @locked_gem.read(VERSION_PATH)
              end
            end
            assert_mock @fetcher_mock
          end

          test "read raises when the lockfile has no checksum" do
            @lockfile.write generate_lockfile(checksum: nil)

            with_stubbed_fetcher DisabledFetcher.new do
              assert_raises RuntimeError, match: /No SHA-256 checksum for playwright-ruby-client-1.2.3/ do
                @locked_gem.read(VERSION_PATH)
              end
            end
          end

          test "read refuses to fetch from a non-HTTPS source" do
            @lockfile.write generate_lockfile(remote: "http://rubygems.org/")

            with_stubbed_fetcher DisabledFetcher.new do
              assert_raises ArgumentError, match: %r{Refusing to fetch playwright-ruby-client-1.2.3 from http://} do
                @locked_gem.read(VERSION_PATH)
              end
            end
          end

          test "version raises when the gem isn't in the lockfile" do
            assert_raises RuntimeError, match: /missing isn't in/ do
              LockedGem.new("missing", lockfile: @lockfile).version
            end
          end
        end

        private

        def tar_entries_in(path)
          path.open("rb") { |io| Gem::Package::TarReader.new(io).to_h { |entry| [entry.full_name, entry.read] } }
        end

        def write_tar_to(path, **entries)
          path.open("wb") do |io|
            Gem::Package::TarWriter.new(io) do |tar|
              entries.each { |name, data| tar.add_file_simple(name, 0o444, data.bytesize) { |file| file.write(data) } }
            end
          end
        end
      end
    end

    include Reading::Tests
    include Parsing::Tests
    include Verification::Tests

    setup do
      @tmpdir = Pathname(Dir.mktmpdir)
      @package = build_gem
      @lockfile = @tmpdir.join("Gemfile.lock")
      @fetcher_mock = FetcherMock.new
      @locked_gem = LockedGem.new("playwright-ruby-client", lockfile: @lockfile)
      @lockfile.write generate_lockfile
    end

    teardown do
      @tmpdir.rmtree
    end

    private

    def with_stubbed_fetcher(mock = @fetcher_mock, &)
      Gem::RemoteFetcher.stub(:fetcher, mock, &)
    end

    def build_gem(source = VERSION_SOURCE, version: "1.2.3")
      @tmpdir.join("build-#{version}-#{Digest::SHA256.hexdigest(source)}").then do |dir|
        dir.join(VERSION_DIR).tap(&:mkpath).join(VERSION_FILE).binwrite(source)
        Dir.chdir(dir) do
          Gem::DefaultUserInteraction.use_ui(Gem::SilentUI.new) do
            dir.join(Gem::Package.build(gem_spec(version), true))
          end
        end
      end
    end

    def gem_spec(version)
      Gem::Specification.new do |spec|
        spec.name = "playwright-ruby-client"
        spec.version = version
        spec.summary = "Test"
        spec.authors = ["Test"]
        spec.files = [VERSION_PATH]
      end
    end

    def generate_lockfile(checksum: Digest::SHA256.file(@package).hexdigest, remote: "https://rubygems.org/")
      format(LOCKFILE, remote:, checksums: checksum ? format(CHECKSUMS, checksum:) : "")
    end
  end
end
