#!/bin/sh

SENTINEL="/data/sms_sent.flag"
API_KEY="${TEXTBELT_API_KEY:?TEXTBELT_API_KEY environment variable is not set}"
PHONE_NUMBER="${PHONE_NUMBER:?PHONE_NUMBER environment variable is not set}"
EVENT_NAME="34. Rostocker Citylauf"

log() {
    echo "[citylauf-checker] $*"
}

# Searches raceresult.com for an event by name.
# Usage: fetch_event "Event Name"
# Prints the matching event object as JSON, or nothing if not found.
# Returns 1 if the API call itself failed.
fetch_event() {
    local filter
    filter=$(printf '%s' "$1" | sed 's/ /%20/g')
    local response

    response=$(curl -sf \
        -H 'accept: */*' \
        -H 'accept-language: en-US,en;q=0.9,de;q=0.8' \
        -H 'cache-control: no-cache' \
        -H 'pragma: no-cache' \
        -H 'user-agent: Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36' \
        "https://my.raceresult.com/RREvents/list?filter=${filter}&group=0&user=0&userID=0&geoLocation=IP&lang=en&modes=last%2Cnext")

    if [ $? -ne 0 ] || [ -z "$response" ]; then
        return 1
    fi

    # Flatten all events across all mode groups, find our event by name (case-insensitive)
    printf '%s' "$response" | jq -r \
        --arg name "$1" \
        '[.[].Events // []] | add // [] | map(select(.name | ascii_downcase | contains($name | ascii_downcase))) | first // empty'
}

# Don't send SMS twice
if [ -f "$SENTINEL" ]; then
    log "SMS already sent, skipping."
    exit 0
fi

log "Fetching event list..."

EVENT=$(fetch_event "$EVENT_NAME")

if [ $? -ne 0 ]; then
    log "API request failed."
    exit 1
fi

log "Response received, checking for event..."

if [ -n "$EVENT" ]; then
    EVENT_DATE=$(printf '%s' "$EVENT" | jq -r '.dateFrom')
    EVENT_LOCATION=$(printf '%s' "$EVENT" | jq -r '.location' | xargs)
    log "Event found: \"$EVENT_NAME\" on $EVENT_DATE in $EVENT_LOCATION. Sending SMS..."

    SMS_RESULT=$(curl -sf -X POST https://textbelt.com/text \
        --data-urlencode phone="$PHONE_NUMBER" \
        --data-urlencode message="The 34. Rostocker Citylauf is online!" \
        -d key="$API_KEY")

    SUCCESS=$(printf '%s' "$SMS_RESULT" | jq -r '.success')
    if [ "$SUCCESS" = "true" ]; then
        QUOTA=$(printf '%s' "$SMS_RESULT" | jq -r '.quotaRemaining')
        log "SMS sent successfully. Quota remaining: $QUOTA"
        touch "$SENTINEL"
    else
        ERROR=$(printf '%s' "$SMS_RESULT" | jq -r '.error // "unknown error"')
        QUOTA=$(printf '%s' "$SMS_RESULT" | jq -r '.quotaRemaining // "n/a"')
        log "SMS failed — error: \"$ERROR\", quota remaining: $QUOTA"
        exit 1
    fi
else
    log "Event not found yet. Will check again next run."
fi