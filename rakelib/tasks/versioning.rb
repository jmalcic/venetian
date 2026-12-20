# frozen_string_literal: true

require "json"
require "open3"
require "rake"
require_relative "../../lib/venetian/upstream"
require_relative "../../lib/venetian/version"
require_relative "helpers"
require_relative "signed_commit"
require_relative "versioning/playwright_client"

module Tasks
  module Versioning # :nodoc: all
    include Rake::DSL
    include Helpers

    NODE_RELEASES_URL = "#{Venetian::Upstream::NODE_DIST_URL}/index.json".freeze
    VERSION_FILE = Venetian.const_source_location(:VERSION).first
    GEMSPEC_FILE = File.join(__dir__, "..", "..", "venetian.gemspec")
    CURRENT_VERSION = Gem::Version.new(Venetian::VERSION)

    def sync_version_task
      desc "Bumps the version if the current compatible Playwright version is greater than the released version"
      task :sync_version do
        patch unless released_playwright_version_current?
      end
    end

    def release_source_task
      desc "Prints the source the current version was released to, if it has been released"
      task :release_source do
        puts released_spec&.last&.uri
      end
    end

    private

    def released_playwright_version_current?
      released_playwright_version == client.compatible_playwright_version
    end

    def patch
      patch_version_file playwright: true
      patch_gemspec
      update_lockfile
      push_signed_commit
    end

    def patch_version_file(playwright: false, node: false)
      patch_version_constants VERSION: next_version(minor: playwright),
                              COMPATIBLE_PLAYWRIGHT_VERSION: (client.compatible_playwright_version if playwright),
                              NODE_VERSION: (latest_node_lts_version if node)
    end

    def patch_version_constants(**values)
      values.compact.each do |name, value|
        gsub version_file, /(?<=\s#{name} = )".+"/, value.dump
      end
    end

    def patch_gemspec
      gsub gemspec_file, /(?<="#{PlaywrightClient::NAME}", ).+$/, client.requirement
    end

    def update_lockfile
      system Hash("BUNDLE_FROZEN" => "false"), "bundle", "install", exception: true
    end

    def push_signed_commit
      SignedCommit.new("Bump version to #{next_version(minor: true)}",
                       [version_file, gemspec_file, "Gemfile.lock"])
                  .push(current_branch)
    end

    def client
      @client ||= PlaywrightClient.new
    end

    def latest_node_lts_version
      @latest_node_lts_version ||= fetch_latest_node_lts_version
    end

    def fetch_latest_node_lts_version
      JSON.parse(read_https(NODE_RELEASES_URL))
          .find { |release| release["lts"] }
          .tap { |release| raise "No LTS release found in #{NODE_RELEASES_URL}" unless release }
          .fetch("version")
          .delete_prefix("v")
    end

    def released_playwright_version
      return unless released_spec

      released_spec.first.metadata["playwright_version"]
    end

    def current_branch
      Open3.capture2("git", "branch", "--show-current").first.chomp
    end

    def gemspec_file
      GEMSPEC_FILE
    end

    def version_file
      VERSION_FILE
    end

    def next_version(minor: false)
      minor ? next_minor_version(CURRENT_VERSION) : next_patch_version(CURRENT_VERSION)
    end

    def next_minor_version(version)
      [version.segments[0], version.segments[1].succ, 0].join(".")
    end

    def next_patch_version(version)
      [*version.segments[0..-2], version.segments.last.succ].join(".")
    end

    def released_spec
      released_specs.first.first
    end

    def released_specs
      @released_specs ||= Gem::SpecFetcher.fetcher.spec_for_dependency(gem_dependency, false).tap do |_, errors|
        raise errors.first.error unless errors.empty?
      end
    end

    def gem_dependency
      Gem::Specification.load(gemspec_file).then do |spec|
        Gem::Dependency.new(spec.name, spec.version)
      end
    end
  end
end
