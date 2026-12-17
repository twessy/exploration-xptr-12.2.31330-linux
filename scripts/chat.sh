#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"
command_text="$*"
[[ -n "$command_text" ]] || die "Usage: bash scripts/chat.sh '.gm fly on'"
need_file "$XDOTOOL_BIN"
window=$("$XDOTOOL_BIN" search --name "World of Warcraft" 2>/dev/null | head -1 || true)
[[ -n "$window" ]] || die "No World of Warcraft window found"
"$XDOTOOL_BIN" windowfocus --sync "$window"
"$XDOTOOL_BIN" key Return
sleep 1
"$XDOTOOL_BIN" type --delay 60 "$command_text"
sleep 1
"$XDOTOOL_BIN" key Return
