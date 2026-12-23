#!/usr/bin/env bash
set -euo pipefail

IPA="\${1:-}"
if [ -z "$IPA" ] || [ ! -s "$IPA" ]; then
  echo "Usage: $0 /path/to/ZeroHourReforged-iOS-unsigned.ipa" >&2
  exit 2
fi

: "\${MEDIAFIRE_EMAIL:?Add MEDIAFIRE_EMAIL as a Codemagic Secret}"
: "\${MEDIAFIRE_PASSWORD:?Add MEDIAFIRE_PASSWORD as a Codemagic Secret}"
: "\${MEDIAFIRE_APP_ID:?Add MEDIAFIRE_APP_ID as a Codemagic Secret}"
: "\${MEDIAFIRE_API_KEY:?Add MEDIAFIRE_API_KEY as a Codemagic Secret}"

API="https://www.mediafire.com/api/1.4"
FOLDER_KEY="\${MEDIAFIRE_FOLDER_KEY:-myfiles}"
FILENAME="$(basename "$IPA")"
FILESIZE="$(wc -c < "$IPA" | tr -d ' ')"
FILEHASH="$(shasum -a 256 "$IPA" | awk '{print $1}')"

api_json() {
  local response="$1"
  printf '%s' "$response" | jq -e '.response // empty' >/dev/null || {
    echo "MediaFire API returned an invalid response." >&2
    printf '%s\n' "$response" >&2
    exit 1
  }
}

echo "Requesting MediaFire session token..."
SIGNATURE="$(printf '%s' "\${MEDIAFIRE_EMAIL}\${MEDIAFIRE_PASSWORD}\${MEDIAFIRE_APP_ID}\${MEDIAFIRE_API_KEY}" | shasum -a 1 | awk '{print $1}')"
AUTH_JSON="$(curl --fail --silent --show-error --get "$API/user/get_session_token.php" \
  --data-urlencode "application_id=$MEDIAFIRE_APP_ID" \
  --data-urlencode "signature=$SIGNATURE" \
  --data-urlencode "email=$MEDIAFIRE_EMAIL" \
  --data-urlencode "password=$MEDIAFIRE_PASSWORD" \
  --data-urlencode "token_version=1" \
  --data-urlencode "response_format=json")"
api_json "$AUTH_JSON"
SESSION_TOKEN="$(printf '%s' "$AUTH_JSON" | jq -er '.response.session_token // empty')"

echo "Uploading $FILENAME ($FILESIZE bytes) to MediaFire..."
UPLOAD_JSON="$(curl --fail --silent --show-error --request POST \
  --header 'Content-Type: application/octet-stream' \
  --header "X-Filename: $FILENAME" \
  --header "X-Filesize: $FILESIZE" \
  --header "X-Filehash: $FILEHASH" \
  --data-binary "@$IPA" \
  "$API/upload/simple.php?session_token=$SESSION_TOKEN&folder_key=$FOLDER_KEY&action_on_duplicate=replace&response_format=json")"
api_json "$UPLOAD_JSON"
UPLOAD_KEY="$(printf '%s' "$UPLOAD_JSON" | jq -er '.response.doupload.key // empty')"

echo "Waiting for MediaFire to finish processing the IPA..."
QUICKKEY=""
for attempt in $(seq 1 60); do
  POLL_JSON="$(curl --fail --silent --show-error --get "$API/upload/poll_upload.php" \
    --data-urlencode "key=$UPLOAD_KEY" \
    --data-urlencode "response_format=json")"
  api_json "$POLL_JSON"
  STATUS="$(printf '%s' "$POLL_JSON" | jq -r '.response.douploads[0].status // .response.doupload.status // 0')"
  QUICKKEY="$(printf '%s' "$POLL_JSON" | jq -r '.response.douploads[0].quickkey // .response.doupload.quickkey // empty')"
  if [ "$STATUS" = "99" ] && [ -n "$QUICKKEY" ]; then
    break
  fi
  sleep 5
done
[ -n "$QUICKKEY" ] || { echo "MediaFire upload timed out or did not return a quickkey." >&2; exit 1; }

LINKS_JSON="$(curl --fail --silent --show-error --get "$API/file/get_links.php" \
  --data-urlencode "quick_key=$QUICKKEY" \
  --data-urlencode "session_token=$SESSION_TOKEN" \
  --data-urlencode "response_format=json")"
api_json "$LINKS_JSON"
SHARE_URL="$(printf '%s' "$LINKS_JSON" | jq -r '.response.links[0].normal_download // .response.links.link[0].normal_download // empty')"
DIRECT_URL="$(printf '%s' "$LINKS_JSON" | jq -r '.response.links[0].direct_download // .response.links.link[0].direct_download // empty')"
[ -n "$SHARE_URL" ] || { echo "Upload completed, but MediaFire did not return a share URL." >&2; exit 1; }

OUT_DIR="$(dirname "$IPA")"
{
  echo "File: $FILENAME"
  echo "MediaFire share/download page: $SHARE_URL"
  if [ -n "$DIRECT_URL" ]; then
    echo "Direct download: $DIRECT_URL"
  fi
} > "$OUT_DIR/MediaFire-link.txt"

echo "MediaFire upload complete."
echo "Share/download page: $SHARE_URL"
if [ -n "$DIRECT_URL" ]; then
  echo "Direct download: $DIRECT_URL"
fi
