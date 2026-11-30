#!/usr/bin/env bash
# Usage: fetch.sh <package>
# Clones the pinned upstream tag into work/<package>/src.

source "$(dirname "$0")/lib.sh"
load_package "$1"

rm -rf "$SRC"
mkdir -p "$WORK"
git clone --quiet --depth 1 --branch "$VERSION" \
  "https://github.com/$(field .repo).git" "$SRC"
git -C "$SRC" rev-parse HEAD > "$WORK/commit"
