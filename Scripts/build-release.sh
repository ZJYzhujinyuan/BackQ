#!/bin/bash
# Build from source. Default releases use the same public certificate as v0.3.2.
# --dev is explicitly ad-hoc and never overwrites the distribution image.
set -Eeuo pipefail
trap 'echo "Release check failed at line $LINENO" >&2' ERR
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [[ "$(basename "$(dirname "$ROOT")")" == Versions ]]; then
  DIST="$(cd ../.. && pwd)/dist"
else
  DIST="$ROOT/dist"
fi
case "$*" in
  "") SUFFIX="" ;;
  --dev) SUFFIX="-dev" ;;
  *) echo "Usage: bash Scripts/build-release.sh [--dev]" >&2; exit 2 ;;
esac
python3 -c 'import ds_store, mac_alias' || {
  echo "Install Scripts/requirements-dmg.txt in a virtual environment first." >&2
  exit 1
}
# Public signing fingerprint, not a private key or developer's email.
PIN=CF27584F121EB22575A0CEB02E0F0AECCFFBA3ED
if [[ -z "$SUFFIX" ]]; then
  COUNT="$(security find-identity -p codesigning | awk -v pin="$PIN" 'toupper($2)==pin { n++ } END {print n+0}')"
  if [[ "$COUNT" != 1 ]]; then
    echo "Release requires the unique BackQ Dev identity. Use --dev for a local build." >&2
    exit 1
  fi
fi

mkdir -p "$DIST"
WORK="$(mktemp -d /private/tmp/backq-build.XXXXXX)"
MOUNT="$WORK/volume"
PUBLISH=""
cleanup() {
  if [[ -f "$WORK/mounted" ]]; then
    hdiutil detach -quiet "$MOUNT" || { echo "Detach $MOUNT before cleanup" >&2; return; }
  fi
  rm -rf "$WORK"
  if [[ -n "$PUBLISH" ]]; then rm -rf "$PUBLISH"; fi
}
trap cleanup EXIT
mkdir "$MOUNT"
detach_image() {
  hdiutil detach -quiet "$MOUNT"
  rm -f "$WORK/mounted"
}

xcodebuild -quiet -project BackQ.xcodeproj -scheme BackQ -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath "$WORK/build" \
  CODE_SIGNING_ALLOWED=NO GCC_GENERATE_DEBUGGING_SYMBOLS=NO DEBUG_INFORMATION_FORMAT= build
APP="$WORK/build/Build/Products/Release/BackQ.app"
VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
BUILD="$(plutil -extract CFBundleVersion raw "$APP/Contents/Info.plist")"
VOL="BackQ $VERSION$SUFFIX"
NAME="BackQ-$VERSION$SUFFIX-arm64.dmg"

if [[ -z "$SUFFIX" ]]; then
  if ! codesign --force --options runtime --timestamp --sign "$PIN" "$APP"; then
    echo "Timestamp unavailable, retrying with the same identity." >&2
    codesign --force --options runtime --timestamp=none --sign "$PIN" "$APP"
  fi
else
  codesign --force --options runtime --sign - "$APP"
fi
verify_app() {
  local bundle="$1" details
  codesign --verify --strict "$bundle"
  details="$(codesign -dv --verbose=3 "$bundle" 2>&1)"
  grep -Eq 'flags=.*runtime' <<<"$details"
  if [[ -z "$SUFFIX" ]]; then
    codesign --verify --strict -R="identifier \"com.julian.backq\" and certificate leaf = H\"$PIN\"" "$bundle"
  else
    grep -q 'Signature=adhoc' <<<"$details"
  fi
  [[ "$(lipo -archs "$bundle/Contents/MacOS/BackQ")" == arm64 ]]
  [[ "$(plutil -extract CFBundleShortVersionString raw "$bundle/Contents/Info.plist")" == "$VERSION" ]]
  [[ "$(plutil -extract CFBundleVersion raw "$bundle/Contents/Info.plist")" == "$BUILD" ]]
  python3 Scripts/verify-bundle.py "$bundle"
}
verify_app "$APP"

swift Scripts/installer-art.swift "$WORK"
hdiutil create -size 128m -fs APFS -volname "$VOL" "$WORK/stage.dmg"
hdiutil attach -readwrite -nobrowse -noautoopen -mountpoint "$MOUNT" "$WORK/stage.dmg"
touch "$WORK/mounted"
ditto --noextattr --noqtn "$APP" "$MOUNT/BackQ.app"
ln -s /Applications "$MOUNT/应用程序"
mkdir "$MOUNT/.background"
tiffutil -cathidpicheck "$WORK/install1x.tiff" "$WORK/install2x.tiff" -out "$MOUNT/.background/install.tiff"
python3 Scripts/installer-layout.py "$MOUNT" "$VOL"
detach_image

PUBLISH="$(mktemp -d "$DIST/.staging.XXXXXX")"
hdiutil convert "$WORK/stage.dmg" -format UDZO -o "$PUBLISH/$NAME"
hdiutil verify -quiet "$PUBLISH/$NAME"
hdiutil attach -readonly -nobrowse -noautoopen -mountpoint "$MOUNT" "$PUBLISH/$NAME"
touch "$WORK/mounted"
verify_app "$MOUNT/BackQ.app"
python3 Scripts/installer-layout.py "$MOUNT" "$VOL" --verify
detach_image
( cd "$PUBLISH" && shasum -a 256 "$NAME" > "$NAME.sha256" && shasum -a 256 -c "$NAME.sha256" )
mv "$PUBLISH/$NAME" "$PUBLISH/$NAME.sha256" "$DIST/"
echo "Verified BackQ $VERSION ($BUILD), arm64, runtime. Not notarized."
echo "DMG: $DIST/$NAME"
