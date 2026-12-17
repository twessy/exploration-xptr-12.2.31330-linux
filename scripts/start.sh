#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

need_command unshare
need_command ip
need_command flock
validate_paths
if pgrep -x "$WOW_BINARY" >/dev/null 2>&1 || pgrep -x WowT.exe >/dev/null 2>&1; then
    die "A WoW client is already running. Do not start another boot."
fi
if pgrep -x worldserver >/dev/null 2>&1 || pgrep -x bnetserver >/dev/null 2>&1; then
    die "A TrinityCore server is already running. Stop it before this boot."
fi
mkdir -p "$RUN_DIR" "$LOG_DIR"
exec 9>"$RUN_DIR/boot.lock"
flock -n 9 || die "Another sandbox boot holds the lock"
unshare -Urn ip link set lo up || die "Could not create a private loopback network namespace"
ensure_database
bash "$ROOT/scripts/database.sh"

setsid nohup bash "$ROOT/scripts/run_sandbox.sh" > "$LOG_DIR/supervisor.log" 2>&1 &
supervisor_pid=$!
printf '%s\n' "$supervisor_pid" > "$RUN_DIR/supervisor.pid"
log "Started one offline sandbox supervisor (PID $supervisor_pid)"

client_pid=""
for _ in {1..240}; do
    if [[ -f "$RUN_DIR/client.ready" ]]; then
        client_pid=$(pgrep -n -x "$WOW_BINARY" || true)
        [[ -n "$client_pid" ]] && break
    fi
    kill -0 "$supervisor_pid" 2>/dev/null || die "Sandbox startup failed; see $LOG_DIR/supervisor.log"
    sleep 1
done
[[ -n "$client_pid" ]] || die "No client PID appeared. Do not rerun this boot; inspect the logs and existing processes."
printf '%s\n' "$client_pid" > "$RUN_DIR/client.pid"

setsid nohup python3 -u "$ROOT/scripts/client_session.py" "$client_pid" > "$LOG_DIR/client-session.log" 2>&1 &
session_pid=$!
printf '%s\n' "$session_pid" > "$RUN_DIR/session.pid"
bash "$ROOT/scripts/finish_login.sh" "$client_pid"
