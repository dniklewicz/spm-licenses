#!/bin/bash

set -euo pipefail

binary="${1:?usage: cli-smoke.sh <binary> <expected-version>}"
expected_version="${2:?usage: cli-smoke.sh <binary> <expected-version>}"
work_directory="$(mktemp -d "${TMPDIR:-/tmp}/spm-licenses-smoke.XXXXXX")"
trap 'rm -rf "$work_directory"' EXIT

version="$("$binary" --version)"
if [[ "$version" != "$expected_version" ]]; then
  echo "Expected version $expected_version, got $version."
  exit 1
fi

help="$("$binary" --help)"
if [[ "$help" != *"USAGE: spm-licenses --input"* ]]; then
  echo "Help output does not contain the expected usage."
  exit 1
fi

if "$binary" >"$work_directory/missing-input.txt" 2>&1; then
  echo "Running without --input unexpectedly succeeded."
  exit 1
fi

printf '%s\n' \
  '{' \
  '  "pins": [{' \
  '    "identity": "unsupported",' \
  '    "location": "https://example.com/unsupported",' \
  '    "state": {"revision": "abc"}' \
  '  }],' \
  '  "version": 3' \
  '}' \
  >"$work_directory/Package.resolved"

output="$(
  "$binary" \
    --input "$work_directory/Package.resolved" \
    --output "$work_directory/output"
)"

if [[ "$output" != *"warning: unsupported: unsupported repository location"* ]]; then
  echo "Generation did not report the expected warning."
  exit 1
fi
if [[ "$output" != *"Generated 0; skipped 1."* ]]; then
  echo "Generation did not report the expected summary."
  exit 1
fi

test -f "$work_directory/output/Acknowledgments.plist"
test -d "$work_directory/output/acknowledgments"
plutil -lint "$work_directory/output/Acknowledgments.plist"
