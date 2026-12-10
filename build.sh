#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/.build/仙剑桌面宠物.app"
MACOS_DIR="$APP/Contents/MacOS"
RESOURCES_DIR="$APP/Contents/Resources"
ICONSET="$ROOT/.build/AppIcon.iconset"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
mkdir -p "$RESOURCES_DIR/Skins" "$RESOURCES_DIR/UI"
cp "$ROOT/Assets/Skins/"*.png "$RESOURCES_DIR/Skins/"
cp "$ROOT/Assets/UI/"*.png "$RESOURCES_DIR/UI/"

rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  double=$((size * 2))
  sips -z "$size" "$size" "$ROOT/Assets/AppIcon.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  sips -z "$double" "$double" "$ROOT/Assets/AppIcon.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$RESOURCES_DIR/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>仙剑桌面宠物</string>
    <key>CFBundleExecutable</key>
    <string>DesktopPet</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>local.anydocs.desktop-pet</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DesktopPet</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.24</string>
    <key>CFBundleVersion</key>
    <string>25</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSCameraUsageDescription</key>
    <string>守卫模式检测到有人操作电脑时，会拍摄照片并保存到桌面目录。</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

swiftc \
  -O \
  -swift-version 5 \
  -framework AppKit \
  -framework AVFoundation \
  -framework LocalAuthentication \
  -o "$MACOS_DIR/DesktopPet" \
  "$ROOT/Sources/main.swift"

codesign --force --deep --sign - "$APP" >/dev/null
plutil -lint "$APP/Contents/Info.plist"
echo "构建完成：$APP"

if [[ "${1:-}" == "--run" ]]; then
  open "$APP"
fi
