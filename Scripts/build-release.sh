#!/bin/bash
# BackQ release build: arm64, zipped for GitHub Releases.
# Signing: prefers a local stable identity ("BackQ Dev") if present, because
# macOS Accessibility grants are bound to the code-signing requirement. With a
# stable certificate the grant survives rebuilds; ad-hoc signatures change
# cdhash on every build and invalidate the grant. Contributors without a local
# identity fall back to ad-hoc (end users grant once per downloaded release).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

xcodebuild \
  -project "$ROOT/BackQ.xcodeproj" \
  -scheme BackQ \
  -configuration Release \
  -derivedDataPath "$ROOT/build/DerivedData" \
  build

APP="$ROOT/build/DerivedData/Build/Products/Release/BackQ.app"
# NOTE: no -v flag: a local self-signed identity is "not trusted" by system
# policy but still perfectly usable for signing; -v would hide it.
if security find-identity -p codesigning 2>/dev/null | grep -q '"BackQ Dev"'; then
  codesign --force --deep --sign "BackQ Dev" "$APP"
else
  codesign --force --deep --sign - "$APP"
fi

mkdir -p "$ROOT/dist"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ROOT/dist/BackQ-$VERSION-arm64.zip"

echo "Done: $APP"
echo "Zip:  $ROOT/dist/BackQ-$VERSION-arm64.zip"