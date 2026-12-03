#!/bin/bash
# BackQ release build: arm64, shipped as a DMG (drag to Applications, no unzip step).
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

STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/BackQ.app"
ln -s /Applications "$STAGE/Applications"
cat > "$STAGE/How to install.txt" <<EOF
BackQ $VERSION

1. Drag BackQ.app onto the Applications folder in this window.
2. Open BackQ from Applications (right-click -> Open the first time, it is signed locally, not notarized).
3. Grant Accessibility permission: System Settings -> Privacy & Security -> Accessibility -> enable BackQ.

Nothing else to install. Delete BackQ from Applications to uninstall completely.
EOF
DMG="$ROOT/dist/BackQ-$VERSION-arm64.dmg"
rm -f "$DMG"
hdiutil create -volname "BackQ $VERSION" -srcfolder "$STAGE" -ov -format UDZO -quiet "$DMG"
rm -rf "$STAGE"

echo "Done: $APP"
echo "DMG:  $DMG"