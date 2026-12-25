#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-release}"
[[ "$mode" == debug || "$mode" == release ]] || exit 2
swift build -c "$mode" --product Mac
bin=$(swift build -c "$mode" --show-bin-path)
app="${2:-dist/$mode}/Tegami.app"
res="$app/Contents/Resources"
mkdir -p "$res/Web" "$app/Contents/MacOS" .build/art
cp "$bin/Mac" "$app/Contents/MacOS/Tegami"
cp scripts/Info.plist "$app/Contents/"
if [[ "$mode" == debug ]]; then
  plutil -replace CFBundleIdentifier -string local.tegami.test "$app/Contents/Info.plist"
else
  # Remove local source and object paths from the debug map before signing the app.
  xcrun strip -S "$app/Contents/MacOS/Tegami"
fi
cp Web/{index.html,mail.css,ink.js,mail.js,paper.js} docs/design/ink/{OFL.txt,Yozai-Regular.woff2} "$res/Web/"
cp .env.example "$res/settings.example"
swift scripts/Icon.swift .build/art
iconutil -c icns .build/art/Tegami.iconset -o "$res/Tegami.icns"
cp .build/art/{normal,unread}.png "$res/"
codesign --force --sign - --identifier "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" "$app"
codesign --verify --strict "$app"
echo "$app"
