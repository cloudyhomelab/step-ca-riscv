#!/usr/bin/env bash
# Usage: build.sh <package>
# Builds work/<package>/<binary> from work/<package>/src for the host platform.

source "$(dirname "$0")/lib.sh"
load_package "$1"

cgo=$(field 'if .cgo then 1 else 0 end')
tags=$(field '.tags | join(",")')
# Commit time instead of upstream's build time keeps rebuilds of the same tag identical.
build_time=$(TZ=UTC git -C "$SRC" log -1 --format=%cd --date=format-local:%Y-%m-%dT%H:%M:%SZ)
ldflags="-w -X main.Version=${VERSION#v} -X main.BuildTime=$build_time"
out=$WORK/$(field .binary)

CGO_ENABLED=$cgo go build -C "$SRC" -trimpath -tags "$tags" -ldflags "$ldflags" -o "$out" "$(field .main)"

{
  echo "package:  $PKG $VERSION"
  echo "upstream: https://github.com/$(field .repo) @ $(cat "$WORK/commit")"
  echo "go:       $(go version)"
  echo "cgo:      $cgo"
  echo "tags:     ${tags:-none}"
  echo "kernel:   $(uname -srm)"
  echo "os:       $(. /etc/os-release && echo "$PRETTY_NAME")"
  echo "cpu:"
  for key in isa mmu uarch 'model name'; do
    grep -m1 "^$key" /proc/cpuinfo | sed 's/^/  /' || true
  done
} > "$WORK/build-info.txt"
cat "$WORK/build-info.txt"
