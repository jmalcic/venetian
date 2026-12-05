# frozen_string_literal: true

require "bundler/setup"
require "bundler/gem_tasks"

# With BUNDLE_WITHOUT=default:development, as in the workflows that run with the app token, no gems are installed or set
# up and Ruby's bundled rake runs the version and upstream tasks
if Bundler.settings[:without].include?(:default)
  require "pathname"

  $LOAD_PATH.unshift Pathname(__dir__).join("lib").to_path
else
  require "minitest/test_task"

  Minitest::TestTask.create

  require "rubocop/rake_task"

  RuboCop::RakeTask.new

  task default: %i[test rubocop]
end

import "rakelib/release.rake"
import "rakelib/upstream.rake"
