# step-ca-riscv

Unofficial `linux/riscv64` builds of Smallstep's [`step-ca`](https://github.com/smallstep/certificates) and [`step`](https://github.com/smallstep/cli), published as GitHub releases.

> [!IMPORTANT]
> - This repository only repackages upstream releases for riscv64. It does not own `step-ca` or `step`: their copyright belongs to Smallstep Labs, Inc. and they are licensed by Smallstep under Apache-2.0.
> - Not published, endorsed or supported by Smallstep. Report packaging problems here, not upstream.
> - The repository will be retired once Smallstep publishes official riscv64 builds (upstream request: [smallstep/cli#1710](https://github.com/smallstep/cli/issues/1710)).

- Built from upstream release tags with upstream's flags (`-trimpath`, `-w -X main.Version=… -X main.BuildTime=…`).
- Built and tested natively on riscv64 hardware ([RISE RISC-V Runners](https://riscv-runners.riseproject.dev/)).
- `.deb` package names and install paths match upstream: `step-ca` installs `/usr/bin/step-ca`; `step-cli` installs `/usr/bin/step-cli` plus a `step` alternative.

## Packages

| Package | cgo | Build tags | Why |
|---|---|---|---|
| `step-ca` | on | `noyubikey` | PKCS#11 KMS needs cgo; it dlopens the module, so no extra libraries. YubiKey support would add a `libpcsclite` dependency. |
| `step-cli` | off | | Same as upstream; PKCS#11 in `step` goes through the separate `step-kms-plugin`. |

## Releases

- One release per package and upstream version: tag `<package>/<upstream-tag>-<revision>`, e.g. `step-ca/v0.30.2-1`.
- `<revision>` is the Debian revision; it increases only on a manual rebuild of the same upstream version.
- Assets: `.deb`, upstream-style tarball, `SHA256SUMS`, build info (toolchain, kernel, CPU ISA) and the upstream test results (`go test -json`).

## Verify

```sh
gh attestation verify step-ca_0.30.2-1_riscv64.deb --repo <owner>/step-ca-riscv
sha256sum -c SHA256SUMS --ignore-missing
```

## Pipeline

`versions.json` pins the upstream versions, the Go toolchain and nfpm; Renovate opens PRs to bump them.

| Event | Build and test | Publish |
|---|---|---|
| Pull request | Packages whose `versions.json` entry changed; all if Go, a tool or any other file changed | No |
| Push to `main` | Packages whose pinned version has no release yet | Yes, revision 1 |
| Manual run (`workflow_dispatch`) | The chosen package | Yes, next revision |

Jobs in `.github/workflows/build.yml`:

- `plan` (`scripts/plan.sh`): picks the packages and revisions.
- `build`, on `ubuntu-24.04-riscv`: `fetch.sh`, `build.sh`, `test.sh`, `package.sh`, `notes.sh`.
- `smoke`, on `ubuntu-24.04-riscv`: `smoke.sh` in a `debian:trixie` container. Installs both `.deb`s (a package not built in the run comes from its latest release) and runs the PKCS#11 flow against SoftHSM2:
  - `pkcs11-tool` generates the intermediate key on the token
  - OpenSSL with `pkcs11-provider` creates the CSR; `step certificate sign` signs it with a root
  - `step-ca` serves with the key through its `pkcs11` KMS and issues a certificate
- `release`, on `ubuntu-24.04`: checksums, build provenance attestation, GitHub release.

The riscv64 runners are third-party machines, so their jobs get a read-only token; attestation and release run on GitHub-hosted runners.

## Excluding upstream tests

A test that also fails on amd64 or needs network access goes in the package's `skip_tests` in `versions.json`; it is passed to `go test -skip` and listed in the release notes:

```json
"skip_tests": [
  { "name": "^TestExample$", "reason": "needs network access" }
]
```

## Local run

Needs Go, jq, nfpm (`go install` the module in `versions.json`) and, for `step-ca`, a C compiler. Builds for the host architecture.

```sh
scripts/fetch.sh step-ca
scripts/build.sh step-ca
scripts/test.sh step-ca
NFPM_MAINTAINER='Name <email>' scripts/package.sh step-ca 1
```

## License

- **Packaged software** (`step-ca`, `step`): copyright Smallstep Labs, Inc., Apache-2.0. The upstream `LICENSE` and `debian/copyright` ship unchanged in every artifact.
- **This repository's own files** (scripts, workflows, packaging configuration): [GPL-3.0-or-later](LICENSE). This license does not cover the packaged software.
