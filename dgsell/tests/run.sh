#!/bin/bash
# ================================================================
# Title: tests/run.sh (DGSell)
# Purpose: Run every replay test against the source files (src/manifest.lua) or one given script.
# Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
# Notes: Usage: tests/run.sh [path-to-manifest-or-script]. Needs texlua (or a Lua 5.3+ named in LUA).
#        Each test gets an empty data folder (MOCK_HOME), so tests never share saved files.
# ================================================================
cd "$(dirname "$0")/.." || exit 1
target="${1:-src/manifest.lua}"
lua="${LUA:-texlua}"
failed=0
for test in tests/test_dgsell_*.lua; do
  home=$(mktemp -d)
  output=$(MOCK_HOME=$home "$lua" "$test" tests/mudlet_mock.lua "$target" 2>&1)
  echo "== $test: $(echo "$output" | tail -1)"
  echo "$output" | grep "^FAIL\|error\|traceback" | head -5
  echo "$output" | tail -1 | grep -q " 0 failed" || failed=1
  rm -rf "$home"
done
exit $failed
