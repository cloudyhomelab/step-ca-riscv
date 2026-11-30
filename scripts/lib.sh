# shellcheck shell=bash
# Sourced by the other scripts: resolves a package entry from versions.json.

set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
VERSIONS=$ROOT/versions.json

# Usage: load_package <package>; sets PKG, ENTRY, VERSION, SRC, WORK.
# shellcheck disable=SC2034 # read by the sourcing scripts
load_package() {
  PKG=$1
  ENTRY=$(jq -ce --arg p "$PKG" '.packages[$p]' "$VERSIONS") \
    || { echo "unknown package: $PKG" >&2; exit 2; }
  VERSION=$(jq -r .version <<<"$ENTRY")
  WORK=$ROOT/work/$PKG
  SRC=$WORK/src
}

field() {
  jq -r "$1" <<<"$ENTRY"
}
