#!/bin/bash
# 编译 ClaudePet.app（需要 Xcode Command Line Tools）
set -euo pipefail
cd "$(dirname "$0")"

APP="ClaudePet.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# 同时编译 Apple 芯片和 Intel，最低 macOS 13，方便发给别人
TMP="$(mktemp -d)"
for ARCH in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$ARCH-apple-macos13.0" src/main.swift src/bar.swift src/watch.swift \
    -o "$TMP/ClaudePet-$ARCH" \
    -framework Cocoa -framework WebKit -framework IOKit
done
lipo -create "$TMP/ClaudePet-arm64" "$TMP/ClaudePet-x86_64" -output "$APP/Contents/MacOS/ClaudePet"
rm -rf "$TMP"

cp src/pet.html src/bar.html "$APP/Contents/Resources/"
mkdir -p "$APP/Contents/Resources/en.lproj" "$APP/Contents/Resources/zh-Hans.lproj"
cat > "$APP/Contents/Resources/en.lproj/InfoPlist.strings" <<'STR'
"NSCalendarsFullAccessUsageDescription" = "ClaudePet reads today's meetings to remind you before they start.";
"NSCalendarsUsageDescription" = "ClaudePet reads today's meetings to remind you before they start.";
STR
cat > "$APP/Contents/Resources/zh-Hans.lproj/InfoPlist.strings" <<'STR'
"NSCalendarsFullAccessUsageDescription" = "ClaudePet 读取今天的会议，在开会前提醒你。";
"NSCalendarsUsageDescription" = "ClaudePet 读取今天的会议，在开会前提醒你。";
STR

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>ClaudePet</string>
  <key>CFBundleDisplayName</key><string>ClaudePet</string>
  <key>CFBundleIdentifier</key><string>local.claudepet</string>
  <key>CFBundleExecutable</key><string>ClaudePet</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.1</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string></array>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSCalendarsFullAccessUsageDescription</key><string>ClaudePet 读取今天的会议，在开会前提醒你。</string>
  <key>NSCalendarsUsageDescription</key><string>ClaudePet 读取今天的会议，在开会前提醒你。</string>
</dict>
</plist>
PLIST

# 本地编译：签名要求只认 bundle id，这样重新编译后「辅助功能」权限不会失效。
# package.sh 打包发给别人时用普通的 ad-hoc 签名（RELEASE=1）。
if [ "${RELEASE:-0}" = "1" ]; then
  codesign --force --sign - "$APP" >/dev/null 2>&1 || true
else
  codesign --force --sign - -r='designated => identifier "local.claudepet"' "$APP" >/dev/null 2>&1 || true
fi
echo "✓ Built $(pwd)/$APP"
