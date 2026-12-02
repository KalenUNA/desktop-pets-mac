#!/bin/sh
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/Desktop Pets.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp Info.plist "$contents/Info.plist"
unzip -q Resources.zip -d "$contents/Resources"
xcrun clang -Os -fobjc-arc -fblocks -arch arm64 -arch x86_64 -mmacosx-version-min=11.0 DesktopPets.m \
  -framework Cocoa -framework CoreGraphics -framework ImageIO -framework CoreFoundation -o "$contents/MacOS/DesktopPets"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
ditto -c -k --keepParent "$app" "$work/Desktop-Pets-macOS.zip"
mv "$work/Desktop-Pets-macOS.zip" ./Desktop-Pets-macOS.zip
