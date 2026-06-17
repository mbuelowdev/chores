#!/bin/sh

EVENT_NAME="34. Rostocker Citylauf"
FLAG_FILE="/data/$(printf '%s' "$EVENT_NAME" | sha256sum | awk '{print $1}').flag"

log() {
    echo "[citylauf-checker] $*"
}

if [ -f "$FLAG_FILE" ]; then
    log "SMS already sent, skipping."
    exit 0
fi

log "Checking for $EVENT_NAME..."

filter=$(printf '%s' "$EVENT_NAME" | sed 's/ /%20/g')
response=$(curl -sf \
    -H 'user-agent: Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36' \
    "https://my.raceresult.com/RREvents/list?filter=${filter}&group=0&user=0&userID=0&geoLocation=IP&lang=en&modes=last%2Cnext")

event=$(printf '%s' "$response" | jq -r \
    --arg name "$EVENT_NAME" \
    '[.[].Events // []] | add // [] | map(select(.name | ascii_downcase | contains($name | ascii_downcase))) | first // empty')

if [ -z "$event" ]; then
    log "Not found yet."
    exit 0
fi

log "Found, sending SMS..."
curl -sf -X POST https://textbelt.com/text \
    --data-urlencode phone="$PHONE_NUMBER" \
    --data-urlencode message="The ${EVENT_NAME} is online!" \
    -d key="$TEXTBELT_API_KEY"

touch "$FLAG_FILE"
log "SMS sent."
