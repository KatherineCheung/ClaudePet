#!/bin/bash
# 打包成 dist/ClaudePet.dmg 发给朋友（包含 App、「应用程序」快捷方式、使用说明）
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
ST="$(mktemp -d)"
ditto ClaudePet.app "$ST/ClaudePet.app"
ln -s /Applications "$ST/Applications"
cp "dist/README 使用说明.txt" scripts/install-hooks.py "$ST/"
xattr -cr "$ST/ClaudePet.app"
hdiutil create -volname "ClaudePet" -srcfolder "$ST" -ov -format UDZO dist/ClaudePet.dmg >/dev/null
rm -rf "$ST"
echo "✓ dist/ClaudePet.dmg"
