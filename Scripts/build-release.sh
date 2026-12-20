#!/bin/bash
# BackQ release build: arm64, shipped as a DMG (drag to Applications, no unzip step).
#
# Signing: Accessibility grants are bound to the code-signing requirement, so an
# ad-hoc signature (cdhash changes on every build) invalidates the grant after
# every upgrade. The script therefore prefers a stable local identity and only
# falls back to ad-hoc when none exists.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Versioned layout: when the project lives in <workspace>/Versions/<version>/,
# keep release artifacts in the shared <workspace>/dist/ directory.
if [[ "$(basename "$(dirname "$ROOT")")" == "Versions" ]]; then
  DIST="$(cd "$ROOT/../.." && pwd)/dist"
else
  DIST="$ROOT/dist"
fi

xcodebuild \
  -project "$ROOT/BackQ.xcodeproj" \
  -scheme BackQ \
  -configuration Release \
  -derivedDataPath "$ROOT/build/DerivedData" \
  build

APP="$ROOT/build/DerivedData/Build/Products/Release/BackQ.app"

# NOTE: no -v flag: a local self-signed identity is "not trusted" by system
# policy but still perfectly usable for signing; -v would hide it.
IDENTITIES="$(security find-identity -p codesigning 2>/dev/null || true)"
IDENTITY=""
if grep -q '"BackQ Dev"' <<<"$IDENTITIES"; then
  IDENTITY="BackQ Dev"
elif grep -q '"Apple Development:' <<<"$IDENTITIES"; then
  # Exact name, including the team suffix in parentheses.
  IDENTITY="$(grep '"Apple Development:' <<<"$IDENTITIES" | head -1 | sed -E 's/.*"([^"]+)".*/\1/')"
fi

if [[ -n "$IDENTITY" ]]; then
  echo "Signing with: $IDENTITY"
  # Hardened runtime is required for any future notarization and is harmless here.
  # A secure timestamp keeps the signature valid after the certificate expires.
  if codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP" 2>/dev/null; then
    :
  else
    echo "warning: timestamp unavailable, signing without it"
    codesign --force --options runtime --sign "$IDENTITY" "$APP"
  fi
else
  echo "warning: no code-signing identity found, falling back to ad-hoc"
  codesign --force --sign - "$APP"
fi

# Never ship a bundle whose signature does not verify.
codesign --verify --strict --verbose=2 "$APP"
echo "Signature:"
codesign -dv --verbose=2 "$APP" 2>&1 | grep -E "Identifier|Format|TeamIdentifier|Signature" || true

LIBS="$(lipo -archs "$APP/Contents/MacOS/BackQ")"
if [[ "$LIBS" != "arm64" ]]; then
  echo "error: expected arm64 only, got: $LIBS" >&2
  exit 1
fi

mkdir -p "$DIST"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"

STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/BackQ.app"
ln -s /Applications "$STAGE/Applications"
cat > "$STAGE/How to install.txt" <<EOF
BackQ $VERSION

1. Drag BackQ.app onto the Applications folder in this window.
2. Open BackQ from Applications (right-click -> Open the first time; this build is
   signed but not notarized).
3. Grant Accessibility permission: System Settings -> Privacy & Security ->
   Accessibility -> enable BackQ.

Signed with a stable identity, so future updates keep the permission (an ad-hoc
signature would invalidate it and require re-granting).
Delete BackQ from Applications to uninstall completely.
EOF
DMG="$DIST/BackQ-$VERSION-arm64.dmg"
rm -f "$DMG"
hdiutil create -volname "BackQ $VERSION" -srcfolder "$STAGE" -ov -format UDZO -quiet "$DMG"
rm -rf "$STAGE"

SHA="$(shasum -a 256 "$DMG" | awk '{print $1}')"
SIZE="$(stat -f%z "$DMG")"
# Record the bare file name so downloaders can run `shasum -a 256 -c` next to
# the downloaded DMG (an absolute local path would make the check fail).
( cd "$DIST" && printf '%s  %s\n' "$SHA" "$(basename "$DMG")" > "$(basename "$DMG").sha256" )

echo
echo "Done:   $APP"
echo "DMG:    $DMG"
echo "Size:   $SIZE bytes"
echo "SHA256: $SHA"
echo "Gatekeeper note (expected until notarized):"
spctl -a -t exec -vv "$APP" 2>&1 | sed 's/^/  /' || true
