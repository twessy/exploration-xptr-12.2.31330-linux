#!/usr/bin/env bash
set -uo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

stop_pid() {
    local file=$1 expected=${2:-}
    [[ -f "$file" ]] || return 0
    local pid
    pid=$(<"$file")
    [[ "$pid" =~ ^[0-9]+$ ]] || return 0
    if [[ -n "$expected" && -r "/proc/$pid/comm" ]] && [[ "$(<"/proc/$pid/comm")" != "$expected" ]]; then
        return 0
    fi
    kill -TERM "$pid" 2>/dev/null || true
}

stop_pid "$RUN_DIR/session.pid" python3
if [[ -p "$RUN_DIR/world.in" ]]; then
    timeout 2 bash -c 'printf "server shutdown 0\n" > "$1"' _ "$RUN_DIR/world.in" || true
fi
stop_pid "$RUN_DIR/client.pid" "$WOW_BINARY"
if [[ -n "$WINEPREFIX" && -n "$WINESERVER_BIN" ]]; then
    "$WINESERVER_BIN" -k >/dev/null 2>&1 || true
fi
stop_pid "$RUN_DIR/world.pid" worldserver
stop_pid "$RUN_DIR/bnet.pid" bnetserver
stop_pid "$RUN_DIR/launcher.pid" wine
stop_pid "$RUN_DIR/supervisor.pid" bash
log "Stop requested. MariaDB remains running on its local socket."
