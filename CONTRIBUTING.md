# Contributing to Venetian

Thanks for your interest in improving Venetian! Bug reports, feature requests and pull requests are all welcome.

## Reporting bugs and requesting features

Open an issue using one of the [issue forms](https://github.com/jmalcic/venetian/issues/new/choose). For bugs, the
output with `VENETIAN_DEBUG=1` set is often the most useful thing to include.

Venetian packages Node.js and `playwright-core` for `playwright-ruby-client` and `capybara-playwright-driver`, so some
problems belong to those projects or to Playwright itself. If you're not sure where a problem lies, report it here.

**Please don't report security vulnerabilities in public issues or pull requests.** See [SECURITY.md](SECURITY.md)
for how to report them privately.

## Setting up

You need Ruby 3.3 or later. Then:

```bash
bin/setup                 # bundle install
bundle exec rake          # tests + RuboCop, which is what CI runs
bundle exec rake test     # tests only
bundle exec rubocop       # lint only
N=/pattern/ bundle exec rake test   # run tests matching a name
bin/console               # an interactive prompt with the gem loaded
```

The tests don't need a driver, browsers or network access. To try your change in a real application, build and install
the gem for your platform with `bundle exec rake <platform>:install_platform` (e.g. `x86_64-linux:install_platform`),
which downloads and verifies Node.js and `playwright-core`.

## Making changes

[AGENTS.md](AGENTS.md) describes the layout of the code and the conventions it follows: code style, how tests are
written, and how commits are worded. It's written for coding agents but applies to everyone. In short:

- Add or update tests for your change. They use Minitest with the `test "..." do` style from `test/test_helper.rb`.
- You don't need to test on Windows yourself, as CI covers it. But if your change touches paths, executables or
  running commands, think about how they differ on Windows (path separators, `node.exe`, commands run through
  `cmd.exe`) and add test cases for them.
- Fix RuboCop offences rather than disabling cops.
- Update the README if you change user-facing behaviour.
- Write commit messages as a single imperative sentence describing the behaviour change, e.g. "Check for a later Node.js
  LTS release daily instead of weekly", with the reasoning in the body if it isn't obvious.

## Pull requests

Open pull requests against `main`. You don't need to open an issue first, but for larger changes it can help to
describe what you're planning early in a feature request, to reach a consensus on the approach.

CI runs the tests and RuboCop on several versions of Ruby and Rails, on Linux and Windows, and builds and installs every
platform gem. These all need to pass before a pull request is merged.

Some files are maintainer-owned in [CODEOWNERS](.github/CODEOWNERS): the release tasks in `rakelib/` and the
`Rakefile`, the workflows in `.github/`, `lib/venetian/upstream.rb` and `lib/venetian/gemspec.rb`. Changes are welcome
but get a closer review, because these files ensure the security and correctness of the release process.
In particular, please don't change how the Node.js and `playwright-core` downloads are verified without discussing it
first.

## Versions and releases

Don't change the version in your pull request. That change will be handled separately by the maintainer. The release
cadence is typically at least once every two months.

The bundled Node.js and `playwright-core` versions are kept up to date by automated pull requests, so there's no need
to send pull requests just to bump them.

## Expectations of contributors

- Understand the changes you propose. You're responsible for every change you submit, however you wrote it, so be ready
  to explain it and make sure you've checked that it works.
- Keep pull requests focused on one change, without unrelated edits, but don't split related changes across several
  pull requests unnecessarily. If in doubt, ask ahead.
- Engage in good faith: assume the same of others, respond to review, and be patient with maintainers.
- Follow the [Ruby code of conduct](https://www.ruby-lang.org/en/conduct/) in issues, pull requests and anywhere
  else you interact with the project.

## License

By contributing, you agree that your contributions are licensed under the project's [MIT License](LICENSE.txt).
