#!/bin/bash
# 打包成 dist/ClaudePet.dmg 发给朋友（包含 App、「应用程序」快捷方式、使用说明）
set -euo pipefail
cd "$(dirname "$0")"
RELEASE=1 ./build.sh
ST="$(mktemp -d)"
ditto ClaudePet.app "$ST/ClaudePet.app"
ln -s /Applications "$ST/Applications"
cp "dist/README 使用说明.txt" scripts/install-hooks.py "$ST/"
xattr -cr "$ST/ClaudePet.app"
hdiutil create -volname "ClaudePet" -srcfolder "$ST" -ov -format UDZO dist/ClaudePet.dmg >/dev/null
rm -rf "$ST"
# 打包用的是发布签名；再编一次本地版，免得本机的「辅助功能」权限失效
./build.sh >/dev/null
echo "✓ dist/ClaudePet.dmg"
