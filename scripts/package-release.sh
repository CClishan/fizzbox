#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${1:-0.2.4}"
BUILD_NUMBER="${2:-1}"
APP_DIR="$ROOT_DIR/dist/FizzBox.app"
OUT_DIR="$ROOT_DIR/dist/release"
STAGING_DIR="$OUT_DIR/staging"
DMG_PATH="$OUT_DIR/FizzBox-macOS.dmg"
ZIP_PATH="$OUT_DIR/FizzBox-macOS.zip"

echo "Packaging FizzBox ${VERSION} (${BUILD_NUMBER})..."
FIZZBOX_VERSION="$VERSION" FIZZBOX_BUILD="$BUILD_NUMBER" "$ROOT_DIR/scripts/build-app.sh"

codesign --verify --deep --strict --verbose=2 "$APP_DIR"

rm -rf "$OUT_DIR"
mkdir -p "$STAGING_DIR"
ditto "$APP_DIR" "$STAGING_DIR/FizzBox.app"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
    -volname "FizzBox" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null

ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"
rm -rf "$STAGING_DIR"

(
    cd "$OUT_DIR"
    shasum -a 256 FizzBox-macOS.dmg FizzBox-macOS.zip > SHA256SUMS.txt
)

echo
echo "Release assets:"
ls -lh "$DMG_PATH" "$ZIP_PATH" "$OUT_DIR/SHA256SUMS.txt"
echo
echo "SHA-256:"
cat "$OUT_DIR/SHA256SUMS.txt"
