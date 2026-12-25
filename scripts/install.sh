#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh release
target="$HOME/Applications/Tegami.app"
mkdir -p "$HOME/Applications"
if [[ -e "$target" ]]; then
  [[ $(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist") == local.tegami.mailbox ]] || { echo "目标路径存在其他应用，未覆盖。"; exit 1; }
  if pgrep -f "^$target/Contents/MacOS/Tegami" > /dev/null; then
    echo "请在 Tegami 中按 ⌘Q 后重新安装。"
    exit 1
  fi
fi
stage=$(mktemp -d "$HOME/Applications/.tegami.XXXXXX")
ditto dist/release/Tegami.app "$stage/Tegami.app"
codesign --verify --strict "$stage/Tegami.app"
if [[ -e "$target" ]]; then mv "$target" "$stage/previous.app"; fi
if ! mv "$stage/Tegami.app" "$target"; then
  if [[ -d "$stage/previous.app" ]]; then mv "$stage/previous.app" "$target"; fi
  exit 1
fi
if [[ -d "$stage/previous.app" ]]; then
  mv "$stage/previous.app" "$HOME/.Trash/Tegami-previous-$(date +%Y%m%d%H%M%S).app"
fi
rmdir "$stage"
echo "$target"
