#!/bin/bash
# A separately signed app with its own prefs, lock, settings and mailbox.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p dist
stage=$(mktemp -d "$PWD/dist/origin.XXXXXX")
trap 'rm -rf "$stage"' EXIT
scripts/build.sh release "$stage"
app="$stage/Tegami.app"
plist="$app/Contents/Info.plist"
case "${1:-}" in
  "") id=local.tegami.origin-preview; name="Tegami Origin Preview" ;;
  --cities) id=local.tegami.cities-preview; name="Tegami Cities" ;;
  *) echo "usage: scripts/preview.sh [--cities]" >&2; exit 2 ;;
esac
plutil -replace CFBundleIdentifier -string "$id" "$plist"
plutil -replace CFBundleName -string "$name" "$plist"
codesign --force --sign - --identifier "$id" "$app"
codesign --verify --strict --deep "$app"
target="dist/$name.app"
if [[ -e "$target" ]]; then
  [[ $(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist") == "$id" ]]
  mv "$target" "$stage/old.app"
fi
if ! mv "$app" "$target"; then
  if [[ -d "$stage/old.app" ]]; then mv "$stage/old.app" "$target"; fi
  exit 1
fi
echo "$PWD/$target"
