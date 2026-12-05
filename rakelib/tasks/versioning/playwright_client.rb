# frozen_string_literal: true

require_relative "../locked_gem"

module Tasks
  module Versioning # :nodoc: all
    class PlaywrightClient < LockedGem
      NAME = "playwright-ruby-client"
      VERSION_FILE = "lib/playwright/version.rb"

      def initialize(**)
        super(NAME, **)
      end

      def requirement
        %("~> #{version.segments.first(2).join(".")}.0")
      end

      def compatible_playwright_version
        @compatible_playwright_version ||=
          read(VERSION_FILE).string_constant(:Playwright, :COMPATIBLE_PLAYWRIGHT_VERSION)
      end
    end
  end
end
