#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build dist
work=$(mktemp -d "$PWD/.build/dmg.XXXXXX")
mountpoint="$work/volume"
cleanup() {
  if [[ -d "$mountpoint" ]]; then
    diskutil eject "$mountpoint" || return 1
  fi
  rm -rf "$work"
}
trap cleanup EXIT

# A clean application bundle avoids carrying stale files from local installs.
scripts/build.sh release "$work"
app="$work/Tegami.app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
arch=$(lipo -archs "$app/Contents/MacOS/Tegami")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$arch" == arm64 ]] || exit 1
for field in BASE_URL MODEL API_KEY; do
  grep -qx "$field=" "$app/Contents/Resources/settings.example"
done
if grep -Eqi 'qwenwork|ai-pixel|magpie|deepseek|MODEL_PROVIDER|127\.0\.0\.1' "$app/Contents/Resources/settings.example"; then
  echo "配置模板含有预设服务，已停止打包。" >&2
  exit 1
fi
if grep -Eq '^[[:space:]]*([A-Z_]+_)?API_KEY[[:space:]]*=.*[^[:space:]]' "$app/Contents/Resources/settings.example" ||
  LC_ALL=C grep -aEqR '/Users/|sk-[[:alnum:]_-]{20,}' "$app/Contents"; then
  echo "应用中发现本机路径或疑似密钥，已停止打包。" >&2
  exit 1
fi
name="Tegami-$version-macOS-$arch.dmg"

cp scripts/dmg/{card.html,coast.png} Web/ink.js docs/design/ink/Yozai-Regular.woff2 "$work/"
swiftc -parse-as-library scripts/dmg/Render.swift -o "$work/render"
"$work/render" "$work" "$version"
uvx --from dmgbuild==2.0.0 dmgbuild -s scripts/dmg/settings.py \
  -D app="$app" -D card="$work/card.png" Tegami "$work/$name"

# Check the actual mounted copy, including Finder metadata and the drop target.
hdiutil verify "$work/$name"
diskutil image attach --readOnly --nobrowse --mountPoint "$mountpoint" "$work/$name"
[[ $(readlink "$mountpoint/Applications") == /Applications ]]
[[ -s "$mountpoint/.DS_Store" && -s "$mountpoint/.background.tiff" ]]
codesign --verify --strict --deep "$mountpoint/Tegami.app"
diff -qr "$app" "$mountpoint/Tegami.app"
diskutil eject "$mountpoint"
(cd "$work" && shasum -a 256 "$name" > "$name.sha256")
mv "$work/$name" "$work/$name.sha256" dist/
echo "dist/$name"
