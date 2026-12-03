# ASF Tooling Actions

![GitHub Release](https://img.shields.io/github/v/release/apache/tooling-actions)

This repository contains GitHub Actions written and maintained by the **Apache Software Foundation (ASF) Tooling team**.

**Note:** ASF Tooling is an operational team. Unlike Project Management Committees (PMCs), we do not make Board-approved releases.

If you are looking for infrastructure-related actions, please visit [ASF Infrastructure Actions](https://github.com/apache/infrastructure-actions) instead.

## Versioning Policy

We release the actions in this repository together, with versions like `v0.0.1`. Each version is a [GitHub release](https://github.com/apache/tooling-actions/releases) whose notes say what changed in each action, with any breaking changes listed first. Version tags can't be moved or deleted once they're published.

Refer to an action by the **full commit hash** of a release, with its version in a comment:

```yaml
uses: apache/tooling-actions/upload-to-atr@<COMMIT_HASH> # <VERSION>
```

Dependabot updates both the hash and the comment when a new version is released, and its pull request includes the release notes. Referring to a version tag such as `@v0.0.1` also works, but the commit hash is preferred. Do not use `@main`, as it can change at any time, and Dependabot won't move it to a release.

While versions start with `0.`, Dependabot treats every update as a minor one, so please read the release notes before merging.

## Available Actions

### `apache/tooling-actions/upload-to-atr`

![Status: Production](https://img.shields.io/badge/Status-PRODUCTION-blue)

Upload your artifacts to the Apache Trusted Releases (ATR) system using OIDC and an ephemeral SSH key. See [Uploads from GitHub Actions](https://releases.apache.org/docs/github-actions-uploads) for what to set up in ATR first.

#### Usage Example

Add the following to your workflow `.yml` file. Replace `<COMMIT_HASH>` and `<VERSION>` with the commit hash and version of the [release](https://github.com/apache/tooling-actions/releases) you wish to use.

```yaml
jobs:
  release:
    runs-on: ubuntu-latest
    permissions:
      id-token: write # Required for OIDC
      contents: read
    steps:
      - name: Checkout code
        uses: actions/checkout@<CHECKOUT_COMMIT_HASH>

      - name: Upload to ATR
        uses: apache/tooling-actions/upload-to-atr@<COMMIT_HASH> # <VERSION>
        with:
          project: example
          version: 1.2.3
```

### `apache/tooling-actions/upload-source-to-atr`

![Status: Experimental](https://img.shields.io/badge/Status-EXPERIMENTAL-orange)

Compose a source release candidate:
create a reproducible source archive with `git archive`,
compute its SHA-512 checksum and SWHID,
sign it with the project's GPG key
and upload the files to ATR.
See the [action README](upload-source-to-atr/README.md) for all inputs.

#### Usage Example

```yaml
jobs:
  compose:
    runs-on: ubuntu-latest
    environment: release
    permissions:
      id-token: write # Required for OIDC
      contents: read
    steps:
      - name: Checkout code
        uses: actions/checkout@<COMMIT_HASH>
        with:
          persist-credentials: false

      - name: Compose, sign and upload the source release
        uses: apache/tooling-actions/upload-source-to-atr@<COMMIT_HASH>
        with:
          project: example
          version: 1.2.3
          gpg-private-key: ${{ secrets.EXAMPLE_GPG_SECRET_KEY }}
          gpg-passphrase: ${{ secrets.EXAMPLE_GPG_PASSPHRASE }}
          gpg-fingerprint: ${{ vars.EXAMPLE_GPG_FINGERPRINT }}
```

### `apache/tooling-actions/release-on-atr`

![Status: Production](https://img.shields.io/badge/Status-PRODUCTION-blue)

Resolve the vote on a release candidate, announce a release, or both, on the Apache Trusted Releases (ATR) system using OIDC. See [After the vote](https://releases.apache.org/docs/github-actions-uploads#after-the-vote) in the ATR documentation. See the [README](release-on-atr/README.md) for the inputs and the release policy that ATR needs.

#### Usage Example

```yaml
jobs:
  announce:
    runs-on: ubuntu-latest
    permissions:
      id-token: write # Required for OIDC
      contents: read
    steps:
      - name: Announce on ATR
        uses: apache/tooling-actions/release-on-atr@<COMMIT_HASH> # <VERSION>
        with:
          version: 1.2.3
          announce: "true"
          announce-email-to: announce@apache.org
          announce-body: |
            The Apache Example team is pleased to announce...
```

### `apache/tooling-actions/record-atr-distribution`

![Status: Experimental](https://img.shields.io/badge/Status-EXPERIMENTAL-orange)

Record a distribution of a release on an external platform, such as PyPI, with the Apache Trusted Releases (ATR) system using OIDC. This action is experimental, so its inputs may change between releases. See the [README](record-atr-distribution/README.md) for the inputs.

#### Usage Example

```yaml
jobs:
  record:
    runs-on: ubuntu-latest
    permissions:
      id-token: write # Required for OIDC
      contents: read
    steps:
      - name: Record distribution on ATR
        uses: apache/tooling-actions/record-atr-distribution@<COMMIT_HASH> # <VERSION>
        with:
          version: 1.2.3
          platform: PYPI
          distribution-package: example
          distribution-version: 1.2.3
```

## Development

Each action's `action.yml` calls the scripts beside it, and code that more than one action needs is in `share`. The scripts are tested with [bats](https://bats-core.readthedocs.io/), with `curl` and `rsync` replaced by stubs, so the tests never contact GitHub or ATR.

- `make test` runs the tests. This needs Node.js, for `npx`, and `jq`, `git` and `ssh-keygen`.
- `make check` runs the pre-commit hooks, including actionlint, shellcheck and zizmor.

Both run on every pull request.

### Making a release

1. Run the [Release](https://github.com/apache/tooling-actions/actions/workflows/release.yml) workflow on `main`, with the new version, such as `0.0.2`. It must be higher than the latest release.
2. The workflow runs the tests on that commit, then waits for a release manager to approve it in the `release` environment.
3. Once approved, it drafts a GitHub release with notes generated from the merged pull requests.
4. Edit the notes so that they say what changed in each action, with any breaking changes first, then publish the release. Publishing creates the tag, which can't be moved or deleted afterwards, so check the draft before you publish it.
