#!/bin/bash
# Check the compiled editor. During release, also exercise the staged package pair.
set -eu
cd "$(dirname "$0")/.."
xmllint --noout discord-presence.xml
if [ "$#" -gt 0 ]; then
  folder="$1"
else
  folder="$PWD/dist"
fi
if [ -f "$folder/install.lua" ]; then
  python3 tests/metadata.py "$folder"
  testHome="$(mktemp -d)"
  trap 'rm -rf "$testHome"' EXIT
  mkdir -p "$testHome/discord-presence-data/github" "$testHome/discord-presence-update" "$testHome/Mixed Case"
  cp "$folder/discord-presence.mpackage" "$folder/discord-presence-version.txt" "$testHome/discord-presence-update/"
  DISCORD_TEST_HOME="$testHome" luajit tests/editor.lua
  echo "== Editor and XML: 0 failed"
  luajit tests/update.lua "$folder" "$testHome"
  echo "== Package migration and updater: 0 failed"
else
  luajit tests/editor.lua
  echo "== Editor and XML: 0 failed"
fi
