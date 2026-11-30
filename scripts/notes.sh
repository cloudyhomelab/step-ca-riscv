#!/usr/bin/env bash
# Usage: notes.sh <package> <revision>
# Writes work/<package>/release-notes.md from the build info and test summary.

source "$(dirname "$0")/lib.sh"
load_package "$1"
revision=$2
: "${GITHUB_REPOSITORY:?}"

{
  echo "Unofficial \`linux/riscv64\` build of [$PKG $VERSION](https://github.com/$(field .repo)/releases/tag/$VERSION), packaging revision $revision."
  echo
  echo "> [!IMPORTANT]"
  echo "> Repackaged only. The software is copyright Smallstep Labs, Inc. and licensed by Smallstep under Apache-2.0 (\`LICENSE\` is included). Not published, endorsed or supported by Smallstep; this repository will be retired once Smallstep ships official riscv64 builds."
  echo
  echo "Built and tested natively on riscv64 hardware."
  echo
  echo '```'
  cat "$WORK/build-info.txt"
  echo '```'
  echo
  echo "### Upstream test suite"
  echo
  if [[ -f $WORK/test-summary.md ]]; then
    cat "$WORK/test-summary.md"
  else
    echo "Not run."
  fi
  echo
  echo "### Verify"
  echo
  echo '```sh'
  echo "gh attestation verify <file> --repo $GITHUB_REPOSITORY"
  echo 'sha256sum -c SHA256SUMS --ignore-missing'
  echo '```'
} > "$WORK/release-notes.md"
