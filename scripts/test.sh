#!/usr/bin/env bash
# Usage: test.sh <package>
# Runs the upstream test suite natively. Writes work/<package>/test.json and
# work/<package>/test-summary.md; exits non-zero if any test fails.

source "$(dirname "$0")/lib.sh"
load_package "$1"

cgo=$(field 'if .cgo then 1 else 0 end')
tags=$(field '.tags | join(",")')
skip=$(field '[.skip_tests[].name] | join("|")')

args=(-json -timeout 120m -tags "$tags")
[[ -n $skip ]] && args+=(-skip "$skip")

status=0
CGO_ENABLED=$cgo go test -C "$SRC" "${args[@]}" ./... > "$WORK/test.json" || status=$?

count() {
  jq -s --arg a "$1" '[.[] | select(.Action == $a and .Test != null)] | length' "$WORK/test.json"
}
failed=$(jq -rs '[.[] | select(.Action == "fail") | "- \(.Package) \(.Test // "(package)")"] | unique | .[]' "$WORK/test.json")

{
  echo "| passed | failed | skipped |"
  echo "|---|---|---|"
  echo "| $(count pass) | $(count fail) | $(count skip) |"
  if [[ -n $skip ]]; then
    echo
    echo "Excluded by \`skip_tests\` in versions.json:"
    # shellcheck disable=SC2016 # backticks are Markdown
    field '.skip_tests[] | "- `\(.name)`: \(.reason)"'
  fi
  if [[ -n $failed ]]; then
    echo
    echo "Failed:"
    echo "$failed"
  fi
} > "$WORK/test-summary.md"
cat "$WORK/test-summary.md"

# go test can exit non-zero without a failing test (e.g. a build error in a test package).
exit "$status"
