# frozen_string_literal: true

require "test_helper"
require_relative "../../../rakelib/tasks/versioning"

module Tasks
  module Versioning
    class PlaywrightClientTest < Minitest::Test
      LOCKFILE = <<~LOCK
        GEM
          remote: https://rubygems.org/
          specs:
            playwright-ruby-client (%<version>s)

        PLATFORMS
          ruby

        DEPENDENCIES
          playwright-ruby-client

        CHECKSUMS
          playwright-ruby-client (%<version>s) sha256=%<checksum>s

        BUNDLED WITH
          4.0.12
      LOCK

      setup do
        @tmpdir = Pathname(Dir.mktmpdir)
        @installed = Gem.loaded_specs.fetch("playwright-ruby-client")
        @fetcher_mock = Minitest::Mock.new
        @lockfile = @tmpdir.join("Gemfile.lock")
        @lockfile.write generate_lockfile
        @client = PlaywrightClient.new(lockfile: @lockfile)
      end

      teardown do
        @tmpdir.rmtree
      end

      test "is the locked playwright-ruby-client" do
        assert_equal "playwright-ruby-client", @client.name
        assert_equal @installed.version, @client.version
      end

      test "requirement allows later patches of the locked minor version" do
        @lockfile.write generate_lockfile(version: "1.65.3", checksum: Digest::SHA256.hexdigest(""))

        assert_equal '"~> 1.65.0"', @client.requirement
      end

      test "compatible playwright version is the constant in the locked gem's version file, downloaded once" do
        @fetcher_mock.expect(:download, @installed.cache_file) do |spec, uri, dir|
          spec.full_name == @installed.full_name && uri == "https://rubygems.org/" && Dir.exist?(dir)
        end

        Gem::RemoteFetcher.stub(:fetcher, @fetcher_mock) do
          2.times { assert_equal Playwright::COMPATIBLE_PLAYWRIGHT_VERSION, @client.compatible_playwright_version }
        end

        assert_mock @fetcher_mock
      end

      private

      def generate_lockfile(version: @installed.version, checksum: Digest::SHA256.file(@installed.cache_file).hexdigest)
        format(LOCKFILE, version:, checksum:)
      end
    end
  end
end
