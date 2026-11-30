#!/usr/bin/env bash
# Usage: plan.sh <event> [<base-sha> | <package>]
#   pull_request <base-sha>   packages whose entry changed; all if Go, a tool or any other file changed
#   push                      packages whose pinned version has no release tag yet
#   workflow_dispatch <pkg>   that package, as the next revision
# Prints a JSON array of {package, version, revision, tag}. Needs all tags fetched.

source "$(dirname "$0")/lib.sh"
event=$1
arg=${2:-}

# The Renovate regex in renovate.json relies on this key order.
jq -e '[.packages[], .tools[]] | all(keys_unsorted[0:2] == ["repo", "version"])' "$VERSIONS" >/dev/null \
  || { echo "versions.json: every entry must start with \"repo\" then \"version\"" >&2; exit 1; }

next_revision() {
  local last
  last=$(git -C "$ROOT" tag -l "$1/$2-*" | sed 's/.*-//' | sort -n | tail -1)
  echo $(( ${last:-0} + 1 ))
}

entry() {
  jq -c --arg p "$1" '.packages[$p]' "$VERSIONS"
}

selected=()
mapfile -t packages < <(jq -r '.packages | keys[]' "$VERSIONS")

case $event in
  pull_request)
    others=$(git -C "$ROOT" diff --name-only "$arg" HEAD \
      | grep -vxE 'versions\.json|README\.md|renovate\.json' || true)
    base_versions=$(git -C "$ROOT" show "$arg:versions.json" 2>/dev/null || echo '{}')
    shared_changed=$(jq -n --argjson a "$(jq -c 'del(.packages)' <<<"$base_versions")" \
      --argjson b "$(jq -c 'del(.packages)' "$VERSIONS")" '$a != $b')
    for p in "${packages[@]}"; do
      base=$(jq -c --arg p "$p" '.packages[$p]' <<<"$base_versions")
      if [[ -n $others || $shared_changed == true || $base != "$(entry "$p")" ]]; then
        selected+=("$p")
      fi
    done
    ;;
  push)
    for p in "${packages[@]}"; do
      v=$(entry "$p" | jq -r .version)
      if [[ -z $(git -C "$ROOT" tag -l "$p/$v-*") ]]; then
        selected+=("$p")
      fi
    done
    ;;
  workflow_dispatch)
    [[ -n $(entry "$arg" | jq -r 'select(. != null)') ]] || { echo "unknown package: $arg" >&2; exit 2; }
    selected=("$arg")
    ;;
  *)
    echo "unsupported event: $event" >&2
    exit 2
    ;;
esac

for p in "${selected[@]}"; do
  v=$(entry "$p" | jq -r .version)
  r=$(next_revision "$p" "$v")
  jq -nc --arg p "$p" --arg v "$v" --argjson r "$r" \
    '{package: $p, version: $v, revision: $r, tag: "\($p)/\($v)-\($r)"}'
done | jq -sc .
