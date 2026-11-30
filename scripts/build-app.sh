#!/bin/bash
# Builds a universal (Apple Silicon + Intel) Snapgrid.app and a zip for release.
# Output: build/Snapgrid.app and build/Snapgrid-<version>.zip
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(cat VERSION)"
BUILD="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
APP="build/Snapgrid.app"

echo "Building Snapgrid $VERSION ($BUILD)"
ARCHS=(--arch arm64 --arch x86_64)
swift build -c release "${ARCHS[@]}"
BIN="$(swift build -c release "${ARCHS[@]}" --show-bin-path)/Snapgrid"

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Snapgrid"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Resources/Info.plist > "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Ad-hoc signature: not notarized, but required to run on Apple Silicon.
codesign --force --sign - --options runtime "$APP"
codesign --verify --strict "$APP"

ditto -c -k --sequesterRsrc --keepParent "$APP" "build/Snapgrid-$VERSION.zip"
echo "Done: $APP and build/Snapgrid-$VERSION.zip"
