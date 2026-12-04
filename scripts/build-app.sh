#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="DawnMac"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"
SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"

if [ ! -d "$SDK_PATH" ]; then
  SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
fi

ICON_ICNS="$ROOT_DIR/Resources/AppIcon.icns"
if [ ! -f "$ICON_ICNS" ]; then
  swift "$ROOT_DIR/scripts/generate-icon.swift" "$ICON_ICNS"
fi

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$ICON_ICNS" "$RESOURCES_DIR/AppIcon.icns"

echo "Compiling $APP_NAME with SDK: $SDK_PATH"
SWIFT_FILES=()
while IFS= read -r line; do
  SWIFT_FILES+=("$line")
done < <(find "$ROOT_DIR/Sources/DawnMac" -name '*.swift' | sort)

swiftc \
  -parse-as-library \
  -O \
  -target arm64-apple-macosx14.0 \
  -sdk "$SDK_PATH" \
  -framework SwiftUI \
  -framework AppKit \
  -framework Carbon \
  -framework ServiceManagement \
  -o "$MACOS_DIR/$APP_NAME" \
  "${SWIFT_FILES[@]}"

cat > "$CONTENTS/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleDisplayName</key>
  <string>DawnMac</string>
  <key>CFBundleExecutable</key>
  <string>DawnMac</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.dawnmac.DawnMac</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>DawnMac</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "Built app bundle at: $APP_BUNDLE"
