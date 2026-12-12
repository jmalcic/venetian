# Security Policy

Venetian packages a Node.js binary and the `playwright-core` npm package in platform-specific gems. Because of this
packaging role, this policy covers:

- what Venetian is responsible for
- where to report other issues
- how upstream fixes reach a Venetian release

## Supported versions

Only the latest release of this gem gets security fixes: fixes ship as a new version rather than being backported.
The source gem and every `venetian-<platform>` gem share a version and are released together.

## Reporting a vulnerability

Please report vulnerabilities privately through
[GitHub's private vulnerability reporting](https://github.com/jmalcic/venetian/security/advisories/new), not in a public
issue or pull request.

Expect an acknowledgement within a week. Once a fix is released, it's disclosed in
a [GitHub Security Advisory](https://github.com/jmalcic/venetian/security/advisories), with a CVE where appropriate and
credit to the reporter unless you prefer to remain anonymous. Once GitHub has reviewed an advisory, it's in the
[GitHub Advisory Database](https://github.com/advisories), so Dependabot will flag affected versions.
[ruby-advisory-db](https://github.com/rubysec/ruby-advisory-db) imports reviewed advisories from there, so
`bundler-audit` will flag them from that point.

## Scope

### Venetian

Report these here:

- Integrity issues with the driver. These would mean a platform gem shipping a Node.js or npm package other
  than the verified official release, by getting around the signed checksums or the pinned signing keys.
- Ways for untrusted actors to evade the checks in the release pipeline. This would involve something outside the
  [trusted dependencies](#what-the-workflows-trust) running code with write access to the repository,
  otherwise getting commits onto `main` without review, or publishing a gem without maintainer approval.
- Incorrect execution of the driver. This would mean running an executable other than the bundled driver (or a chosen
  alternative), or the bundled Node using additional CAs not used by Ruby (unless you've
  [overridden this](#certificates)).
- Installation of incorrect packages. This would mean the installation steps (automatic or manual) installing browsers
  or system dependencies other than dependencies requested by Playwright.

### Upstream

Report these to the project concerned:

- Node.js: [Node.js security policy](https://github.com/nodejs/node/blob/main/SECURITY.md).
- Playwright, including its browser builds: [Microsoft's security policy](https://github.com/microsoft/playwright/blob/main/SECURITY.md).
- [`playwright-ruby-client`](https://github.com/YusukeIwaki/playwright-ruby-client) and
  [`capybara-playwright-driver`](https://github.com/YusukeIwaki/capybara-playwright-driver).

This project aims to avoid shipping vulnerable versions of Node.js or `playwright-core` already fixed upstream.
If this happens, report it to this project.

### Out of scope

- Fixed vulnerabilities in the bundled Node.js or `playwright-core`, unless this project is behind
  on releasing the fix.
- Anything that requires an attacker to set environment variables, or write to the gem directory or
  browsers directory. See [Trusted inputs](#trusted-inputs).
- A compromised development dependency using credentials given to a workflow that uses the dependency.
  Report that to the dependency, also informing this project.
- Other users disrupting automatic installation, for example via the lock file.
- Dependency installation behaving differently on Linux distributions not supported by Playwright.

## Bundled versions

`Venetian::NODE_VERSION` is pinned to a Node.js LTS release. A scheduled workflow checks daily for the latest LTS
release and opens or updates a pull request bundling the new Node and queuing a release for a new version of the gem.
Once the PR is merged and the release approved, the new version is released.

The bundled `playwright-core` always matches the Playwright version `playwright-ruby-client` supports, so it's only
updated once a release of the client supports the new version. The process is the same as for Node but triggered by
a Dependabot PR for the client gem, where a workflow ensures the bump covers both the Ruby and npm dependencies and
queues a release for a new version simultaneously.

To see what your application uses, from its directory:

```bash
$ bundle exec playwright --version
$ bundle exec ruby -rvenetian/version -e 'puts Venetian::NODE_VERSION'
```

## Supply chain

- Node.js downloads are checked against `SHASUMS256.txt.asc`, signed by Node.js release keys. `playwright-core` is
  checked against npm registry signatures, signed by npm registry signing keys. Both sets of keys are pinned in the
  repository, and only change through a pull request reviewed by the maintainer.
- Gems are only published from `main`, by GitHub Actions using
  [trusted publishing](https://guides.rubygems.org/trusted-publishing/), after the tests pass and every platform gem has
  been built and installed from the same commit. The release builds the gems again, from downloads checked using the
  same process, and publishing requires maintainer approval.
- The GitHub Actions used by the workflows are locked to specific versions.
- Browsers aren't part of the gem. Playwright downloads them when they're installed.

### What the workflows trust

Most workflows install the bundle and run the Rake tasks with it, so they trust the gems they install:

- The release runs on `main`, and trusts every gem in its reviewed `Gemfile.lock`.
- Workflows on pull requests that install the pull request's bundle can only read the repository.

The jobs that get a token from the repository's GitHub App don't install the bundle. They only install the locked
Bundler, run the Rake tasks with Ruby's own `rake`, and don't set up the bundle's gems. When a task updates
`Gemfile.lock`, it runs `bundle install`, which resolves the bundle again without installing its gems. So the token is
trusted to Ruby, Bundler, the repository's own code, the job's locked actions, and `git` and `gh` on the runner:

- The scheduled Node.js and key updates run on `main`, and open pull requests.
- When Dependabot opens a pull request updating `Gemfile.lock`, a job runs `rake sync_version` on that branch, so it
  can commit the matching version bump. It reads the version of Playwright that `playwright-ruby-client` supports from
  the locked gem, checked against the checksum in `Gemfile.lock`, without installing or loading it.

The version sync job runs code from the pull request's branch with write access. That's accepted, and limited by the
GitHub App's permissions, since code in the job could use the App's private key to get its own token:

- Commits to `main` need a pull request with an approving review, and must be signed. Changes to the workflows, Rake
  tasks and release code need maintainer review.
- The GitHub App can only write the repository's contents and pull requests; it can't change workflows.
- Publishing a gem needs maintainer approval, and only happens from `main`.
- Tags can't be moved or deleted.

## Security considerations

### Automatic installation

With Rails system tests or plain Capybara, the gem has Playwright install browsers and their system dependencies before
they're used, as if you'd run the `venetian:install` task. On Linux, Playwright installs dependencies with the system
package manager, through `sudo` when you aren't root, and on Windows with its PowerShell script. Make sure user
permissions are appropriate for how you want to handle this. To disable automatic installation,
see [Automatic browser and dependency installation](README.md#automatic-browser-and-dependency-installation).

### Cached browsers

If you cache the browsers directory in CI, a cache saved by an untrusted branch or fork could put a malicious browser in
it. Save the cache only from trusted branches, and elsewhere restore only. If the restored directory is read-only,
the gem won't attempt to install browsers into it.

### Certificates

The bundled Node trusts the certificate authorities Ruby's OpenSSL does, unless you set `VENETIAN_BUNDLED_CA=1` or
choose other certificate authorities through `NODE_OPTIONS` or `NODE_USE_SYSTEM_CA`. `NODE_EXTRA_CA_CERTS` adds to them
either way. The gem never turns off certificate verification. See [Certificates](README.md#certificates) for details.

### Trusted inputs

The gem trusts its environment. Anyone who can set variables such as `VENETIAN_INSTALL_DIR`,
`PLAYWRIGHT_BROWSERS_PATH`, `NODE_OPTIONS`, `SSL_CERT_FILE` or `SSL_CERT_DIR` can already choose what runs or what's
trusted, so that alone isn't a vulnerability.

### Untrusted content

Venetian provides and launches the Playwright driver, but does not provide additional isolation.
How safely browsers handle the sites you drive with them, in tests or in uses such as end-to-end monitoring,
is up to Playwright and the browsers. Report sandbox escapes and similar issues [upstream](#upstream).
