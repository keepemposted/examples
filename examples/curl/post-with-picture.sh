#!/usr/bin/env bash
# Post a picture to one or more accounts, with its alt text.
# Usage: KEEPEMPOSTED_API_KEY=kep_live_... ./post-with-picture.sh WHEN PICTURE "ALT TEXT" "TEXT" ACCOUNT_ID [ACCOUNT_ID ...]
# WHEN is draft, next_free or a time such as 2026-11-27T09:00. PICTURE is a file on this
# computer (poster.png), uploaded with the request, or a public https address that
# Keep 'em Posted fetches. Needs jq.
set -euo pipefail
BASE="${KEEPEMPOSTED_API_URL:-https://api.keepemposted.com}"
: "${KEEPEMPOSTED_API_KEY:?Set KEEPEMPOSTED_API_KEY to an API key (app.keepemposted.com, Settings, API keys)}"
WHEN="${1:?Give WHEN: draft, next_free or a time such as 2026-11-27T09:00}"
PICTURE="${2:?Give the picture: a file on this computer, or a public https address}"
ALT_TEXT="${3:?Give the alt text: what the picture shows}"
TEXT="${4:?Give the text of the post}"
shift 4
[ "$#" -gt 0 ] || { echo "Give one or more account ids (accounts.sh lists them)" >&2; exit 1; }

# 1. The picture is stored; the answer has its id.
if [[ "$PICTURE" == https://* ]]; then
  # Keep 'em Posted fetches it from the address.
  FETCH=$(jq -n --arg url "$PICTURE" --arg alt "$ALT_TEXT" '{url: $url, alt_text: $alt}')
  MEDIA=$(curl -sS --fail-with-body -X POST "$BASE/v1/media/from-url" \
    -H "Authorization: Bearer $KEEPEMPOSTED_API_KEY" \
    -H "Content-Type: application/json" \
    -d "$FETCH") || { echo "$MEDIA" >&2; exit 1; }
else
  # The file's bytes are the whole body; its name and alt text go in the query.
  [ -f "$PICTURE" ] || { echo "No such file: $PICTURE" >&2; exit 1; }
  QUERY=$(jq -rn --arg name "$(basename "$PICTURE")" --arg alt "$ALT_TEXT" '"name=\($name|@uri)&alt_text=\($alt|@uri)"')
  MEDIA=$(curl -sS --fail-with-body -X POST "$BASE/v1/media?$QUERY" \
    -H "Authorization: Bearer $KEEPEMPOSTED_API_KEY" \
    -H "Content-Type: application/octet-stream" \
    --data-binary @"$PICTURE") || { echo "$MEDIA" >&2; exit 1; }
fi
MEDIA_ID=$(jq -r '.media.id' <<<"$MEDIA")

# 2. The post with that picture.
IDEMPOTENCY_KEY="${IDEMPOTENCY_KEY:-$(uuidgen 2>/dev/null || cat /proc/sys/kernel/random/uuid)}"
BODY=$(jq -n --arg text "$TEXT" --arg when "$WHEN" --arg media "$MEDIA_ID" '
  {text: $text, media_ids: [$media], accounts: ($ARGS.positional | map({account_id: .}))}
  + (if $when == "draft" then {} else {schedule_at: $when} end)' --args "$@")

curl -sS --fail-with-body -X POST "$BASE/v1/posts" \
  -H "Authorization: Bearer $KEEPEMPOSTED_API_KEY" \
  -H "Content-Type: application/json" \
  -H "Idempotency-Key: $IDEMPOTENCY_KEY" \
  -d "$BODY"
echo
