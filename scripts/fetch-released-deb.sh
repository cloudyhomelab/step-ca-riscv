#!/usr/bin/env bash
# Usage: fetch-released-deb.sh <package> <dir>
# Downloads the .deb from this repository's newest release of <package>.
# Lets the smoke test pair a freshly built package with the released other one.

set -euo pipefail
pkg=$1
dir=$2
: "${GITHUB_REPOSITORY:?}" "${GH_TOKEN:?}"

api=(curl -fsSL -H "Authorization: Bearer $GH_TOKEN" -H "Accept: application/vnd.github+json")
url=$("${api[@]}" "https://api.github.com/repos/$GITHUB_REPOSITORY/releases?per_page=100" \
  | jq -r --arg p "$pkg/" '[.[] | select(.tag_name | startswith($p))][0].assets // [] | .[] | select(.name | endswith(".deb")) | .browser_download_url')

if [[ -z $url ]]; then
  echo "no released .deb for $pkg; build it in the same run" >&2
  exit 1
fi
curl -fsSL -o "$dir/${url##*/}" "$url"
