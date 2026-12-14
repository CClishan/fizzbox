#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${FIZZBOX_VERSION:-0.3.5}"
BUILD_NUMBER="${FIZZBOX_BUILD:-1}"

INSTALL_TO_APPLICATIONS=false
if [ "${1:-}" = "--install" ]; then
    INSTALL_TO_APPLICATIONS=true
fi

echo "Building FizzBox in release mode..."
swift build -c release

APP_DIR="$ROOT_DIR/dist/FizzBox.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$ROOT_DIR/.build/release/FizzBox" "$MACOS_DIR/FizzBox"
chmod +x "$MACOS_DIR/FizzBox"

echo "Generating AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate-icon.swift" "$RESOURCES_DIR/AppIcon.icns"

if [ -f "$ROOT_DIR/assets/icon.svg" ]; then
    cp "$ROOT_DIR/assets/icon.svg" "$RESOURCES_DIR/icon.svg"
fi

if [ -f "$ROOT_DIR/LICENSE" ]; then
    cp "$ROOT_DIR/LICENSE" "$RESOURCES_DIR/LICENSE.txt"
fi

if [ -f "$ROOT_DIR/THIRD_PARTY_NOTICES.md" ]; then
    cp "$ROOT_DIR/THIRD_PARTY_NOTICES.md" "$RESOURCES_DIR/THIRD_PARTY_NOTICES.md"
fi

if [ -f "$ROOT_DIR/web/assets/agents/LICENSE-LobeHub.txt" ]; then
    cp "$ROOT_DIR/web/assets/agents/LICENSE-LobeHub.txt" "$RESOURCES_DIR/LICENSE-LobeHub.txt"
fi

if [ -d "$ROOT_DIR/.build/release/FizzBox_FizzBoxUI.bundle" ]; then
    cp -R "$ROOT_DIR/.build/release/FizzBox_FizzBoxUI.bundle" "$RESOURCES_DIR/"
fi

if [ -f "$ROOT_DIR/Sources/FizzBoxUI/Resources/Fonts/AlloVariable.ttf" ]; then
    mkdir -p "$RESOURCES_DIR/Fonts"
    cp "$ROOT_DIR/Sources/FizzBoxUI/Resources/Fonts/AlloVariable.ttf" "$RESOURCES_DIR/Fonts/AlloVariable.ttf"
fi

if [ -f "$ROOT_DIR/Sources/FizzBoxUI/Resources/Fonts/OFL-Allo.txt" ]; then
    cp "$ROOT_DIR/Sources/FizzBoxUI/Resources/Fonts/OFL-Allo.txt" "$RESOURCES_DIR/OFL-Allo.txt"
fi

cat > "$CONTENTS_DIR/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>FizzBox</string>
    <key>CFBundleExecutable</key>
    <string>FizzBox</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.fizzbox.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>FizzBox</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>FizzBox broadcasts agent status to your local devices (such as iPhone OLED mirror) over Wi-Fi.</string>
    <key>NSBonjourServices</key>
    <array>
        <string>_fizzbox._tcp</string>
    </array>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_DIR"

echo "Built bundle: $APP_DIR"
du -sh "$APP_DIR"

if [ "$INSTALL_TO_APPLICATIONS" = true ]; then
    TARGET_APP="/Applications/FizzBox.app"
    echo "Installing to $TARGET_APP..."
    rm -rf "$TARGET_APP"
    ditto "$APP_DIR" "$TARGET_APP"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$TARGET_APP" >/dev/null 2>&1 || true
    echo "Installed: $TARGET_APP"
fi
