#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

pid=${1:-}
[[ "$pid" =~ ^[0-9]+$ ]] || die "A numeric client PID is required"
focus_window() {
    window=$("$XDOTOOL_BIN" search --name "World of Warcraft" 2>/dev/null | head -1 || true)
    [[ -n "$window" ]] || die "No World of Warcraft window found"
    "$XDOTOOL_BIN" windowfocus --sync "$window"
}
for _ in {1..60}; do
    if "$XDOTOOL_BIN" search --name "World of Warcraft" >/dev/null 2>&1; then
        break
    fi
    sleep 1
done
log "Letting the client settle for $LOGIN_SETTLE seconds"
sleep "$LOGIN_SETTLE"
kill -0 "$pid" 2>/dev/null || die "The client exited during startup"
focus_window
eval "$("$XDOTOOL_BIN" getwindowgeometry --shell "$window")"
"$XDOTOOL_BIN" mousemove "$((X + WIDTH / 2))" "$((Y + HEIGHT * 45 / 100))"
"$XDOTOOL_BIN" click 1
sleep 0.25
printf '%s' "$LOCAL_EMAIL" | "$XCLIP_BIN" -selection clipboard >/dev/null 2>&1
sleep 0.2
"$XDOTOOL_BIN" key Home
"$XDOTOOL_BIN" key shift+End
"$XDOTOOL_BIN" key BackSpace
"$XDOTOOL_BIN" key ctrl+v
"$XDOTOOL_BIN" key Tab
sleep 3
focus_window
"$XDOTOOL_BIN" type --delay 60 "$LOCAL_PASSWORD"
sleep 0.5
focus_window
"$XDOTOOL_BIN" key Return
log "Submitted the synthetic offline login"
