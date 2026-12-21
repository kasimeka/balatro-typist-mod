#!/usr/bin/env bash
set -euo pipefail

: "${THUNDERSTORE_API_KEY:?Set THUNDERSTORE_API_KEY to your Thunderstore service account token}"
ZIP="${1:?Usage: $0 path/to/typist-X.Y.Z.zip}"
FILENAME="$(basename "$ZIP")"
FILESIZE="$(stat -c%s "$ZIP")"
API="https://thunderstore.io/api/experimental"
AUTH="Authorization: Bearer ${THUNDERSTORE_API_KEY}"

# 1. Initiate upload
INIT_JSON="$(curl -sSfL -X POST "${API}/usermedia/initiate-upload/" \
  -H "$AUTH" \
  -H "Content-Type: application/json" \
  -d "{\"filename\":\"${FILENAME}\",\"file_size_bytes\":${FILESIZE}}")"

UUID="$(echo "$INIT_JSON" | jq -r '.user_media.uuid')"
UPLOAD_URL="$(echo "$INIT_JSON" | jq -r '.upload_urls[0].url')"
PART_NUM="$(echo "$INIT_JSON" | jq -r '.upload_urls[0].part_number')"

# 2. PUT the zip and capture ETag
ETAG="$(curl -sSfL -D - -o /dev/null -X PUT "$UPLOAD_URL" \
  -H "Content-Type: application/octet-stream" \
  --upload-file "$ZIP" \
  | awk -F': ' 'tolower($1)=="etag"{gsub(/\r|"/,"",$2); print $2}')"

# 3. Finish upload
curl -sSfL -X POST "${API}/usermedia/${UUID}/finish-upload/" \
  -H "$AUTH" \
  -H "Content-Type: application/json" \
  -d "{\"parts\":[{\"ETag\":\"${ETAG}\",\"PartNumber\":${PART_NUM}}]}" > /dev/null

# 4. Submit package to Balatro
curl -sSfL -X POST "${API}/submission/submit/" \
  -H "$AUTH" \
  -H "Content-Type: application/json" \
  -d "{
    \"author_name\": \"kasimeka\",
    \"communities\": [\"balatro\"],
    \"community_categories\": {\"balatro\": [\"qol\", \"mods\"]},
    \"has_nsfw_content\": false,
    \"upload_uuid\": \"${UUID}\"
  }" | jq .
