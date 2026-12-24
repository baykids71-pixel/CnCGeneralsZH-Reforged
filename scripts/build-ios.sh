#!/usr/bin/env bash
# Build an unsigned arm64 iOS app and package it as an IPA.
# Requires a macOS host with Xcode, CMake and the Xcode command line tools.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CODE="$ROOT/GeneralsMD/Code"
BUILD="${ZH_IOS_BUILD_DIR:-$ROOT/build-ios}"
CONFIG="${ZH_IOS_CONFIGURATION:-Release}"
JOBS="${ZH_BUILD_JOBS:-4}"
BUNDLE_ID="${ZH_IOS_BUNDLE_ID:-io.github.baykids71pixel.zerohourreforged}"

fail() { echo "[ios] ERROR: $1" >&2; exit 1; }
command -v xcodebuild >/dev/null 2>&1 || fail "Xcode is required."
command -v xcrun >/dev/null 2>&1 || fail "Xcode command line tools are required."
command -v cmake >/dev/null 2>&1 || fail "CMake is required (brew install cmake)."
command -v zip >/dev/null 2>&1 || fail "zip is required."

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
[ -d "$SDK" ] || fail "iPhoneOS SDK not found."
echo "[ios] SDK: $SDK"
echo "[ios] deployment target: iOS 16.0"
echo "[ios] architecture: arm64"
echo "[ios] bundle id: $BUNDLE_ID"

# Build the fingerprint helper for the macOS HOST. CMake is cross-compiling to iOS,
# so it cannot execute a target-architecture helper during configuration.
# This standalone tool hashes the committed source manifest and runs natively on the host.
HOST_TOOLS="$BUILD/host-tools"
mkdir -p "$HOST_TOOLS"
HOST_CXX="$(xcrun --find clang++)"
HOST_FINGERPRINT="$HOST_TOOLS/build_fingerprint"
"$HOST_CXX" -std=c++11 "$CODE/Tools/fingerprint/build_fingerprint.cpp" -o "$HOST_FINGERPRINT"
[ -x "$HOST_FINGERPRINT" ] || fail "Could not build the native host fingerprint helper."
echo "[ios] host fingerprint helper: $HOST_FINGERPRINT"

# Fetch the exact third-party sources pinned by the repository. The game itself is never downloaded.
"$CODE/Tools/vendor.sh" --no-art

cmake -S "$CODE" -B "$BUILD" -G Xcode \
  -DCMAKE_SYSTEM_NAME=iOS \
  -DCMAKE_OSX_SYSROOT="$SDK" \
  -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=16.0 \
  -DZH_HOST_BUILD_FINGERPRINT="$HOST_FINGERPRINT" \
  -DZH_IOS_BUNDLE_ID="$BUNDLE_ID" \
  -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED=NO \
  -DCMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED=NO

cmake --build "$BUILD" --config "$CONFIG" --target generals zh_overlay --parallel "$JOBS"

APP="$BUILD/$CONFIG/generals.app"
if [ ! -d "$APP" ]; then
  APP="$(find "$BUILD" -type d -name generals.app -print -quit)"
fi
[ -n "$APP" ] && [ -d "$APP" ] || fail "Xcode did not produce generals.app."
[ -f "$APP/Info.plist" ] || fail "The app bundle has no Info.plist."

# Include the shipped Reforged INI/data overlay. Player-owned EA archives and optional large art archives stay external.
mkdir -p "$APP/Resources/Overlay"
[ -d "$BUILD/overlay" ] || fail "The Reforged overlay was not staged."
rsync -a --delete "$BUILD/overlay/" "$APP/Resources/Overlay/"

EXECUTABLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist")
BINARY="$APP/$EXECUTABLE"
[ -f "$BINARY" ] || fail "The app executable '$EXECUTABLE' is missing."
lipo -verify_arch arm64 "$BINARY" || fail "The app executable is not arm64."
# Force and verify the bundle metadata before packaging.
plutil -lint "$APP/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$APP/Info.plist" 2>/dev/null || /usr/libexec/PlistBuddy -c "Add :CFBundleIdentifier string $BUNDLE_ID" "$APP/Info.plist"
/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist" | grep -Fxq "$BUNDLE_ID" || fail "CFBundleIdentifier is missing or incorrect."
/usr/libexec/PlistBuddy -c 'Print :CFBundlePackageType' "$APP/Info.plist" | grep -qx APPL || fail "CFBundlePackageType must be APPL."
/usr/libexec/PlistBuddy -c 'Print :UIFileSharingEnabled' "$APP/Info.plist" | grep -qx true || fail "Files sharing keys are missing: UIFileSharingEnabled must be true."
/usr/libexec/PlistBuddy -c 'Print :LSSupportsOpeningDocumentsInPlace' "$APP/Info.plist" | grep -qx true || fail "Files sharing keys are missing: LSSupportsOpeningDocumentsInPlace must be true."

# Remove nonessential local/debug symbols while preserving the arm64 executable.
xcrun --sdk iphoneos strip -S -x "$BINARY" || fail "Could not strip nonessential symbols from the iOS executable."
echo "[ios] Bundle ID verified: $BUNDLE_ID"
echo "[ios] Executable size after strip: $(du -h "$BINARY" | awk '{print $1}')"

# Normalize the source plist before copying and archiving the app.
[ ! -L "$APP/Info.plist" ] || fail "The app Info.plist must be a regular file."
plutil -convert xml1 "$APP/Info.plist" || fail "Could not normalize Info.plist to XML."
plutil -lint "$APP/Info.plist"

IPA_DIR="$BUILD/ipa-work"
rm -rf "$IPA_DIR"
mkdir -p "$IPA_DIR/Payload"
ditto "$APP" "$IPA_DIR/Payload/generals.app"

# Reject symlinks that escape the packaged app bundle.
while IFS= read -r link; do
  target="$(readlink "$link")"
  case "$target" in
    /*) echo "ERROR: absolute symlink in IPA payload: $link -> $target" >&2; exit 1 ;;
  esac
  resolved="$(python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$link")"
  case "$resolved" in
    "$(cd "$IPA_DIR/Payload/generals.app" && pwd -P)"/*) ;;
    *) echo "ERROR: escaping symlink: $link -> $target" >&2; exit 1 ;;
  esac
done < <(find "$IPA_DIR/Payload/generals.app" -type l)
echo "Symlink validation passed."
IPA="$BUILD/ZeroHourReforged-iOS-unsigned.ipa"
rm -f "$IPA"
(
  cd "$IPA_DIR"
  /usr/bin/zip -9qry "$IPA" Payload
)
[ -s "$IPA" ] || fail "IPA packaging failed."
echo "[ios] App: $APP"
echo "[ios] IPA: $IPA"
echo "[ios] IPA size: $(du -h "$IPA" | awk '{print $1}')"
# Validate the exact app bundle that will be placed in the IPA, not only the build output.
PAYLOAD_APP="$IPA_DIR/Payload/generals.app"
PAYLOAD_PLIST="$PAYLOAD_APP/Info.plist"
[ -d "$PAYLOAD_APP" ] || fail "The IPA payload is missing Payload/generals.app."
[ -f "$PAYLOAD_PLIST" ] || fail "The IPA payload is missing Info.plist."
[ ! -L "$PAYLOAD_PLIST" ] || fail "The packaged Info.plist must be a regular file, not a symlink."
plutil -lint "$PAYLOAD_PLIST"
cmp -s "$APP/Info.plist" "$PAYLOAD_PLIST" || fail "Payload Info.plist differs from the source app."
PAYLOAD_BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PAYLOAD_PLIST")
[ "$PAYLOAD_BUNDLE_ID" = "$BUNDLE_ID" ] || fail "The packaged IPA bundle ID is '$PAYLOAD_BUNDLE_ID', expected '$BUNDLE_ID'."
PAYLOAD_EXECUTABLE=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$PAYLOAD_PLIST")
[ -x "$PAYLOAD_APP/$PAYLOAD_EXECUTABLE" ] || fail "The packaged IPA executable is missing or not executable."
[ -d "$PAYLOAD_APP/Resources/Overlay/Data/INI" ] || fail "The packaged Reforged INI overlay is missing."
INI_COUNT=$(find "$PAYLOAD_APP/Resources/Overlay/Data/INI" -type f | wc -l | tr -d ' ')
[ "$INI_COUNT" -gt 0 ] || fail "The packaged Reforged INI overlay is empty."

# Check the final archive itself and inspect its embedded Info.plist.
unzip -tq "$IPA" || fail "The IPA archive failed its integrity test."
PLIST_COUNT=$(unzip -Z -1 "$IPA" | grep -Fxc "Payload/generals.app/Info.plist" || true)
[ "$PLIST_COUNT" = 1 ] || fail "Expected exactly one root app Info.plist in the IPA, found $PLIST_COUNT."
ROUNDTRIP="$BUILD/ipa-roundtrip"
rm -rf "$ROUNDTRIP"
mkdir -p "$ROUNDTRIP"
unzip -q "$IPA" -d "$ROUNDTRIP" || fail "Could not extract the IPA for round-trip verification."
cmp -s "$PAYLOAD_PLIST" "$ROUNDTRIP/Payload/generals.app/Info.plist" || fail "Extracted Info.plist differs from the packaged file."
echo "[ios] Round-trip extraction preserved the root Info.plist."
ARCHIVE_PLIST="$BUILD/ipa-Info.plist"
unzip -p "$IPA" Payload/generals.app/Info.plist > "$ARCHIVE_PLIST"
plutil -lint "$ARCHIVE_PLIST"
ARCHIVE_BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$ARCHIVE_PLIST")
[ "$ARCHIVE_BUNDLE_ID" = "$BUNDLE_ID" ] || fail "The archived IPA has an invalid or missing bundle ID."

echo "[ios] Bundle ID verified in app and IPA: $BUNDLE_ID"
echo "[ios] Reforged INI files packaged: $INI_COUNT"
echo "[ios] Executable size: $(du -h "$PAYLOAD_APP/$PAYLOAD_EXECUTABLE" | awk '{print $1}')"
echo "[ios] App bundle size: $(du -sh "$PAYLOAD_APP" | awk '{print $1}')"
echo "[ios] IPA size: $(du -h "$IPA" | awk '{print $1}')"
echo "[ios] IPA archive and embedded metadata verified."
echo "[ios] This is an unsigned development build; signing is still required for installation."
