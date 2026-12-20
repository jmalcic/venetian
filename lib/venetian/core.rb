# frozen_string_literal: true

require "venetian/version"
require "venetian/upstream"
require "venetian/trust_store"
require "venetian/executable"
require "venetian/browser_installer"
require "venetian/gemspec"

#--
# Shared core for both entry points: configuration and command helpers.
#++
module Venetian
  class << self
    # Whether to install system dependencies along with browsers when they're installed automatically. Defaults to
    # +true+.
    attr_accessor :auto_install_dependencies
  end

  class Error < StandardError; end

  self.auto_install_dependencies = true

  def self.execute(*, echo: true, **) # :nodoc:
    Executable.execute(*, echo: echo, **)
  end

  def self.system(*, echo: true, **) # :nodoc:
    Executable.system(*, echo: echo, **)
  end

  def self.debug? # :nodoc:
    ENV["VENETIAN_DEBUG"] == "1"
  end
end
