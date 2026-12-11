#!/bin/sh

# No wsid: the server assigns a fresh session id (wsid) via redirect; a hardcoded one expires
START_URL='https://termine.stadt-koeln.de/m/kundenzentren/extern/calendar/?uid=6cfd65c8-3caf-43a4-9efd-b4c5100eaab6&lang=de'
# Service selection copied from the browser's search request
BODY='action_type=search&steps=servicessearch_resultsbookingfinish&step_current=services&step_current_index=0&step_goto=%2B1&access_code_key=&services=&services=7170bbc0-5274-4491-a213-748aa6068372&service_7170bbc0-5274-4491-a213-748aa6068372_amount=0&services=1e639a5d-157c-4013-8c7e-d932aa752ac2&service_1e639a5d-157c-4013-8c7e-d932aa752ac2_amount=0&services=4ad03e48-ec8b-459e-87ce-74987ea450ff&service_4ad03e48-ec8b-459e-87ce-74987ea450ff_amount=1&service_b34e9c64-897f-4138-8f50-da2fa9e5dbcc_amount=1&services=5dedb745-50bf-4d73-9b5e-5ff7afa5a0a2&service_5dedb745-50bf-4d73-9b5e-5ff7afa5a0a2_amount=0&service_95e79ea2-3a79-4674-b032-49d5b4795528_amount=1&services=3f9b491d-0205-4548-b083-f0129be36daa&service_3f9b491d-0205-4548-b083-f0129be36daa_amount=0&service_19dec625-4f0b-4930-ba10-ef0211795249_amount=1&service_dbdee078-3540-4014-b6b9-b0bcaa140549_amount=1&service_6e929cf2-77cf-4651-88c8-c58aaea2a573_amount=1&services=25271c21-c352-4c56-8ce7-77d519d5a52f&service_25271c21-c352-4c56-8ce7-77d519d5a52f_amount=0&services=3cf14f30-6b4c-43dc-a4c9-b059cd1dfadc&service_3cf14f30-6b4c-43dc-a4c9-b059cd1dfadc_amount=0&services=3db5c6e0-5dd8-4ed2-b6b3-34829f4d8640&service_3db5c6e0-5dd8-4ed2-b6b3-34829f4d8640_amount=0&services=f7bcd75c-62e5-4c20-8ac1-c395d7b820ac&service_f7bcd75c-62e5-4c20-8ac1-c395d7b820ac_amount=0&service_4a3c7175-6e43-4fa5-b255-2b4d463d864f_amount=1&service_0ae1ae8a-5e5d-4fa3-9d89-52d3c36c8909_amount=1&service_8b91f1df-d4b5-422f-b7bd-6fb0a171929f_amount=1&service_1b5e6a72-77f4-4856-bccb-1170456cec7b_amount=1&services=ae4d353e-e6fc-4412-8759-5d05d76c354f&service_ae4d353e-e6fc-4412-8759-5d05d76c354f_amount=0'
UA='Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36'
FLAG_FILE="/data/koeln-termin.flag"
# Epoch seconds; no checks until then (e.g. to wait out an IP ban)
PAUSE_UNTIL_FILE="/data/koeln-termin-pause-until"
STARTUP_FLAG_FILE="/data/koeln-termin-startup.flag"
FAILING_SINCE_FILE="/data/koeln-termin-failing-since"
FAIL_NOTIFIED_FLAG_FILE="/data/koeln-termin-fail-notified.flag"
DISCORD_USERS="1012247275940085862 166158031657107456"
ADMIN_USER="1012247275940085862"
FAIL_ALERT_SECONDS=3600
JAR=$(mktemp)
trap 'rm -f "$JAR"' EXIT

log() {
    echo "[koeln-termin-checker] $*"
}

if [ -f "$FLAG_FILE" ]; then
    log "Already notified, skipping."
    exit 0
fi

if [ -f "$PAUSE_UNTIL_FILE" ] && [ "$(date +%s)" -lt "$(cat "$PAUSE_UNTIL_FILE")" ]; then
    log "Paused until $(date -d "@$(cat "$PAUSE_UNTIL_FILE")"), skipping."
    exit 0
fi

# DM via egon's bot token: open a DM channel, then post into it
discord_dm() {
    channel=$(curl -sf -X POST https://discord.com/api/v10/users/@me/channels \
        -H "Authorization: Bot $DISCORD_TOKEN" -H 'Content-Type: application/json' \
        -d "{\"recipient_id\":\"$1\"}" | jq -r '.id // empty')
    [ -n "$channel" ] || return 1
    jq -n --arg c "$2" '{content: $c}' | curl -sf -o /dev/null -X POST "https://discord.com/api/v10/channels/$channel/messages" \
        -H "Authorization: Bot $DISCORD_TOKEN" -H 'Content-Type: application/json' -d @-
}

# Log, and DM the admin once when the site has failed for 1 h straight
fail() {
    log "$1"
    [ -f "$FAILING_SINCE_FILE" ] || date +%s > "$FAILING_SINCE_FILE"
    since=$(cat "$FAILING_SINCE_FILE")
    if [ $(( $(date +%s) - since )) -ge "$FAIL_ALERT_SECONDS" ] && [ ! -f "$FAIL_NOTIFIED_FLAG_FILE" ]; then
        if discord_dm "$ADMIN_USER" "Termin-Checker Köln: Die Abfrage schlägt seit über einer Stunde fehl. Letzter Fehler: $1"; then
            touch "$FAIL_NOTIFIED_FLAG_FILE"
            log "Failure DM sent."
        else
            log "Failure DM failed."
        fi
    fi
    exit 1
}

if [ ! -f "$STARTUP_FLAG_FILE" ]; then
    failed=0
    for user in $DISCORD_USERS; do
        discord_dm "$user" "Der Termin-Checker für das Kundenzentrum Köln ist jetzt aktiv. Er prüft einmal pro Stunde und meldet sich einmal, sobald Termine frei sind. Danach hört er auf." \
            || { log "Startup DM to $user failed."; failed=1; }
    done
    # Retry next run if any DM failed
    [ "$failed" -eq 0 ] && touch "$STARTUP_FLAG_FILE" && log "Startup DMs sent."
fi

# Fresh session: the form token must match the session cookies
page=$(curl -sfL -b "$JAR" -c "$JAR" -A "$UA" -w '\n%{url_effective}' "$START_URL")
URL=$(printf '%s' "$page" | tail -n 1)
token=$(printf '%s' "$page" | grep -o "__RequestVerificationToken' value='[^']*" | sed "s/.*value='//")
if [ -z "$token" ]; then
    fail "Could not get form token."
fi

response=$(curl -sf -b "$JAR" -c "$JAR" -A "$UA" -e "$URL" -H 'Origin: https://termine.stadt-koeln.de' \
    --data-urlencode "__RequestVerificationToken=$token" -d "$BODY" "$URL")

if printf '%s' "$response" | grep -q 'Keine freien Termine gefunden'; then
    rm -f "$FAILING_SINCE_FILE" "$FAIL_NOTIFIED_FLAG_FILE"
    log "No appointments."
    exit 0
fi

# Guard against error pages being mistaken for free slots
if ! printf '%s' "$response" | grep -q 'Auswahl des Termins'; then
    fail "Unexpected response, not the appointment page."
fi
rm -f "$FAILING_SINCE_FILE" "$FAIL_NOTIFIED_FLAG_FILE"

log "Appointments available, sending Discord DMs..."
failed=0
for user in $DISCORD_USERS; do
    if discord_dm "$user" "Termine frei beim Kundenzentrum Köln: $START_URL"; then
        log "DM sent to $user."
    else
        log "DM to $user failed."
        failed=1
    fi
done

# Retry next run if any DM failed; otherwise stop checking for good
[ "$failed" -eq 0 ] || exit 1
touch "$FLAG_FILE"
log "Done, further checks disabled."
