# Venetian

Want stable system tests with Playwright, but don't want a Heath Robinson/Rube Goldberg setup in CI to try to keep the
Ruby gem and Node package in sync? This gem packages a Node executable plus the common Playwright package, in the same
way Playwright is packaged for other languages.

## Installation

Install the gem and add to the application's Gemfile by executing:

```bash
bundle add venetian --group test
```

## Usage

### Rails system tests

In your system test case, choose the Playwright driver. This gem sets `:playwright_cli_executable_path` to the base
command to run Playwright. All options, including your own override for `:playwright_cli_executable_path`,
are passed to `capybara-playwright-driver`.

```ruby
require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :playwright
end
```

### Using Capybara directly

Likewise, register the Playwright driver before using it later:

```ruby
Capybara.register_driver :playwright do |app|
  Capybara::Playwright::Driver.new(app)
end
```

### Using `playwright-ruby-client` without Capybara

Require the Capybara-free entry point instead, either in your Gemfile if you use `Bundler.require`:

```ruby
gem "venetian", require: "venetian/playwright"
```

Or directly:

```ruby
require "venetian/playwright"
```

Browsers aren't installed automatically in this case, so [install them first](#installing-browsers-manually).

Then use `Venetian.start` in place of `Playwright.create` (same arguments, with the bundled executable as the default
`:playwright_cli_executable_path`).

```ruby
Venetian.start do |playwright|
  playwright.chromium.launch do |browser|
    # ...
  end
end
```

### Automatic browser and dependency installation

With Capybara or Rails system tests, the gem will automatically install a browser and dependencies for you before
attempting to use it.

Browsers are installed to:
- `$XDG_CACHE_HOME/ms-playwright` on Linux
- `~/Library/Caches/ms-playwright` on macOS
- `%LOCALAPPDATA%\ms-playwright` on Windows

In CI, you will want to
[cache this directory](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching)
to avoid downloads on every run.

On Linux,
[Playwright currently only officially supports Debian and Ubuntu](https://playwright.dev/docs/intro#system-requirements)
due to e.g. differences between package managers and package names across distros,
so dependency installation happens only if a compatible package manager is found.
Depending on what you're doing, you may not need to install dependencies,
but if you do and your distro is unsupported, you will need to work out what you need and deal with that first.

On Windows, Firefox also needs the
[Microsoft Visual C++ Redistributable](https://learn.microsoft.com/cpp/windows/latest-supported-vc-redist),
which Playwright doesn't install; you'll get a warning after installation if it's missing.

This behaviour is skipped if:
- you disable it with `Venetian.auto_install_browsers = false` (or just dependency installation with
  `Venetian.auto_install_dependencies = false`)
- you pass `:playwright_cli_executable_path`, `:playwright_server_endpoint_url`,
  `:browser_server_endpoint_url` or `:executablePath`
- you pass `:channel` with a system-wide browser like `chrome` or `msedge`

Browsers already installed (e.g. from a restored cache) aren't downloaded again, and if the browsers directory
(or `PLAYWRIGHT_BROWSERS_PATH`, if set) is read-only, browsers aren't installed into it. In both cases, dependencies
are still installed if needed.

When parallelizing tests, installations are serialized across processes. If you use Rails system tests,
all browsers required for the run are installed together before disabling auto-installation and then forking.

### Installing browsers manually

If you can't rely on automatic installation, you can use the included Rake task to install browsers.
With Rails this is included automatically when `venetian` is required (but not `venetian/playwright`).

```bash
$ RAILS_ENV=test rails venetian:install

# Or a specific browser
$ RAILS_ENV=test rails venetian:install[firefox]
```

Otherwise in your Rakefile add:

```ruby
load "tasks/venetian.rake"
```

And then run:

```bash
$ rake venetian:install
```

You can also install programmatically without Rake:

```ruby
Venetian::BrowserInstaller.install(:chromium)
```

### Running Playwright yourself

The gem provides a `playwright` executable which you can use to run Playwright yourself.

```bash
$ playwright --version
Version 1.61.1
```

### Certificates

The bundled Node has its own OpenSSL and certificate authorities, which can diverge from your system's.
To avoid this, this gem runs Node with `--use-openssl-ca`, pointing it at the certificate authorities Ruby's OpenSSL
uses (`OpenSSL::X509::DEFAULT_CERT_FILE` and `DEFAULT_CERT_DIR`, or `SSL_CERT_FILE` and `SSL_CERT_DIR` if set).
Playwright then only trusts what e.g. `Net::HTTP` does, such as a corporate proxy's certificate
authority installed on your system.

To use Node's bundled certificate authorities instead, set `VENETIAN_BUNDLED_CA=1`. The gem does not pass the CAs
trusted by Ruby if you've chosen others with `--use-bundled-ca` or `--use-system-ca` in `NODE_OPTIONS`,
or with `NODE_USE_SYSTEM_CA=1`. `NODE_EXTRA_CA_CERTS` works as usual either way.

### Getting more output

Noisy output during a test run is often frustrating, so the gem is quiet by default.
You can get more output with `VENETIAN_DEBUG=1`.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake test` to run the tests.
You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`.
To release a new version, update the version number in `version.rb`. Once that's merged to `main`, CI passes and
every platform gem has been built and installed, GitHub Actions publishes the gems to
[rubygems.org](https://rubygems.org) after the maintainer approves the release.

## Security

See [SECURITY.md](SECURITY.md) for how to report a vulnerability and other security considerations.

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/jmalcic/venetian.
See [CONTRIBUTING.md](CONTRIBUTING.md) for how to get started.
This project is intended to be a safe, welcoming space for collaboration, and contributors are expected
to adhere to the [code of conduct](https://www.ruby-lang.org/en/conduct/).

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).

## Code of Conduct

Everyone interacting in this project's codebases, issue trackers, chat rooms and mailing lists is expected
to follow the [code of conduct](https://www.ruby-lang.org/en/conduct/).
