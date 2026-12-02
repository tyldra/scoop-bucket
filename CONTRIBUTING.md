# Contributing

> Does this bucket accept contributions, and how do its own changes land?

This repository is published for reading and use. It does not accept
issues, pull requests or feature requests. Report security problems
privately as described in [SECURITY.md](SECURITY.md).

## For maintainers

Each release of a tool that ships here opens a pull request that writes its
manifest, `bucket/<name>.json`, and merges it once CI passes. To change a
manifest, edit the script that prints it in the tool's repository; the next
release brings the change here. Never edit a URL or hash by hand.

### Adding a tool

Any tyldra tool, command line or app, gets here the same way:

1. Its release attaches a `.zip` (or an installer Scoop can unpack) for x64,
   and for Arm when it has one, each with a build provenance attestation.
2. Its release writes a manifest with `version`, `description`, `homepage`,
   `license`, and `url` and `hash` (under `architecture` for `64bit` and
   `arm64`): `bin` for a command-line tool, `shortcuts` for an app, both for
   an app with a command. An app that keeps settings beside itself lists them
   in `persist`.
3. A job in its release opens the pull request through the tyldra-release app,
   with the organization's `TAP_APP_CLIENT_ID` variable and
   `TAP_APP_PRIVATE_KEY` secret, as the jobs for tyldra/homebrew-tools do.
4. When it has its own uninstall, it also gets `tests/<name>.ps1` here, which
   CI runs after installing it: it must remove the tool, its shims, its
   download and this bucket. Without one, CI checks `scoop uninstall`.
5. A row in `README.md`, under What's here, once its first release is here.

winget takes no repository here: a tool's release sends its manifests to
microsoft/winget-pkgs. Install scripts (PowerShell, cmd) ship with the tool's
own releases.

### Checking a change

CI runs on Linux except for one job. `manifests` checks every manifest on
Linux: valid JSON with Scoop's fields, and each download matching its hash.
`install` installs each manifest a pull request changes on Windows, and on
Arm when it has an Arm download, checks its commands and shortcuts, then
removes it (`scripts/test-install.ps1`). When that script, a test or the
workflow changes, it first does the same, with an update between, for a
made-up command-line tool and app. A pull request that changes none of these
starts no Windows runner.
`workflows` runs actionlint and zizmor when `.github` changes,
`changes` decides which of those run, and `check` passes only when every
job passed or was rightly skipped. The `main` ruleset requires `check`.
When a `ci` run fails, `ci-retry` waits five minutes and re-runs its failed
jobs once.

Every change lands by pull request, squash-merged with the pull request
title as the commit subject. Dependabot's pull requests for the workflow
actions land through `dependabot-auto-merge` as in the other tyldra
repositories. Subjects use `type(scope): summary`, such as
`feat(keynook): update to 0.10.0`: lowercase, imperative, no trailing
period, the scope being the manifest's name, left out for changes to the
bucket itself.
