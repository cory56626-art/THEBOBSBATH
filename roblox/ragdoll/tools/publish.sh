#!/usr/bin/env bash
# Publish build/place.rbxl to the game's place (tools/place.json) through the Roblox Open Cloud Assets API.
# Uses ROBLOX_OPEN_CLOUD_API_KEY when bound, otherwise the session proxy.
#   ./tools/publish.sh                    -> publish build/place.rbxl (players get it)
#   PUBLISHED=false ./tools/publish.sh    -> save a new version without publishing it (for tests)
#   ./tools/publish.sh build/place-test.rbxl
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
PLACE_ID="${PLACE_ID:-$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["place"])' "$HERE/tools/place.json")}"
PUBLISHED="${PUBLISHED:-true}"
FILE="${1:-$HERE/build/place.rbxl}"

roblox_curl() {
  if [[ -n "${ROBLOX_OPEN_CLOUD_API_KEY:-}" ]]; then
    printf 'x-api-key: %s\n' "$ROBLOX_OPEN_CLOUD_API_KEY" | curl -sS --header @- "$@"
  else
    curl -sS "$@"
  fi
}

resp=$(roblox_curl -X PATCH "https://apis.roblox.com/assets/v1/assets/${PLACE_ID}" \
  --form-string "request={\"assetId\": ${PLACE_ID}, \"assetType\": \"Place\", \"published\": ${PUBLISHED}}" \
  --form "fileContent=@${FILE};type=application/octet-stream")
echo "upload: $resp"
op=$(printf '%s' "$resp" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("path",""))' 2>/dev/null || true)
[ -z "$op" ] && exit 1

for _ in $(seq 1 40); do
  sleep 2
  status=$(roblox_curl "https://apis.roblox.com/assets/v1/${op}")
  if printf '%s' "$status" | grep -q '"done": *true'; then
    echo "result: $status"
    printf '%s' "$status" | grep -q '"error"' && exit 1
    # the new version number, for tools/run_luau.py
    printf '%s' "$status" | python3 -c 'import json,sys; r=json.load(sys.stdin).get("response",{}); print("version:", r.get("revisionId") or r.get("assetVersionNumber") or "?")' || true
    exit 0
  fi
done
echo "still processing: $status"
exit 1
