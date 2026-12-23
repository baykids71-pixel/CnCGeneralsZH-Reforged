#!/usr/bin/env bash
set -euo pipefail

IPA="${1:-}"
if [ -z "$IPA" ] || [ ! -s "$IPA" ]; then
  echo "Usage: $0 /path/to/ZeroHourReforged-iOS-unsigned.ipa" >&2
  exit 2
fi

: "${MEGA_EMAIL:?Add MEGA_EMAIL as a Codemagic Secret}"
: "${MEGA_PASSWORD:?Add MEGA_PASSWORD as a Codemagic Secret}"

MEGACMD="/Applications/MEGAcmd.app/Contents/MacOS"
export PATH="$MEGACMD:$PATH"
[ -x "$MEGACMD/mega-login" ] || { echo "MEGAcmd was not installed." >&2; exit 1; }

FILENAME="$(basename "$IPA")"
OUT_DIR="$(dirname "$IPA")"
BUILD_LABEL="${CM_BUILD_ID:-${CM_BUILD_NUMBER:-$(date +%Y%m%d-%H%M%S)}}"
BUILD_LABEL="$(printf "%s" "$BUILD_LABEL" | tr -cd "A-Za-z0-9._-")"
REMOTE_ROOT="${MEGA_REMOTE_DIR:-/ZeroHourReforgedBuilds}"
REMOTE_DIR="${REMOTE_ROOT%/}/$BUILD_LABEL"
REMOTE_FILE="$REMOTE_DIR/$FILENAME"

cleanup() { mega-logout >/dev/null 2>&1 || true; }
trap cleanup EXIT

echo "Logging in to MEGA..."
mega-login "$MEGA_EMAIL" "$MEGA_PASSWORD"
echo "Preparing MEGA folder: $REMOTE_DIR"
mega-mkdir -p "$REMOTE_DIR"
echo "Uploading $FILENAME to MEGA..."
mega-put "$IPA" "$REMOTE_DIR/"
echo "Creating a public download link..."
set +o pipefail
EXPORT_OUTPUT="$(yes | mega-export -a "$REMOTE_FILE")"
set -o pipefail
SHARE_URL="$(printf "%s\n" "$EXPORT_OUTPUT" | grep -Eo "https://mega\.nz/[^[:space:]]+" | tail -n 1 || true)"
[ -n "$SHARE_URL" ] || { echo "MEGA upload finished, but no public link was returned." >&2; printf "%s\n" "$EXPORT_OUTPUT" >&2; exit 1; }

{
  echo "File: $FILENAME"
  echo "MEGA download link: $SHARE_URL"
  echo "MEGA remote path: $REMOTE_FILE"
} > "$OUT_DIR/MEGA-link.txt"

echo "MEGA upload complete."
echo "Download link: $SHARE_URL"
