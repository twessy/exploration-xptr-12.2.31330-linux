#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

client_pid=${1:-}
[[ "$client_pid" =~ ^[0-9]+$ ]] || die "A numeric client PID is required"
kill -0 "$client_pid" 2>/dev/null || die "The client is not running"

session_pid=""
if [[ -f "$RUN_DIR/session.pid" ]]; then
    session_pid=$(<"$RUN_DIR/session.pid")
fi
if [[ ! "$session_pid" =~ ^[0-9]+$ ]] || ! kill -0 "$session_pid" 2>/dev/null; then
    setsid nohup python3 -u "$ROOT/scripts/client_session.py" "$client_pid" > "$LOG_DIR/client-session.log" 2>&1 &
    session_pid=$!
    printf '%s\n' "$session_pid" > "$RUN_DIR/session.pid"
fi

if grep -q 'WIRE ACK HANDLED' "$LOG_DIR/worldserver.log" 2>/dev/null; then
    log "The encrypted realm session is already established"
    exit 0
fi

bash "$ROOT/scripts/login_client.sh" "$client_pid"
encrypt_key=""
for _ in {1..1200}; do
    if grep -q 'EEM PRESEND DELAY.*patch window open' "$LOG_DIR/worldserver.log" 2>/dev/null; then
        encrypt_key=$(sed -n 's/.*WIRE KEYMAT encryptkey=\([0-9a-fA-F]*\).*/\1/p' "$LOG_DIR/worldserver.log" | tail -1)
        [[ -n "$encrypt_key" ]] && break
    fi
    kill -0 "$client_pid" 2>/dev/null || die "Client exited before the encryption handshake"
    sleep 0.05
done
[[ -n "$encrypt_key" ]] || die "The encryption setup window was not reached; do not retry this boot automatically"
kill -STOP "$client_pid"
if ! python3 "$ROOT/scripts/configure_encryption.py" "$client_pid" "$encrypt_key"; then
    kill -CONT "$client_pid" 2>/dev/null || true
    die "Could not configure local encryption trust"
fi
kill -CONT "$client_pid"

for _ in {1..1200}; do
    if grep -q 'WIRE ACK HANDLED' "$LOG_DIR/worldserver.log" 2>/dev/null; then
        log "Encrypted realm session established. Realm selection and Enter World are automated."
        log "Use bash scripts/chat.sh '.gm on' for chat commands and bash scripts/stop.sh when finished."
        exit 0
    fi
    kill -0 "$client_pid" 2>/dev/null || die "Client exited before encrypted-mode acknowledgment"
    sleep 0.05
done
die "Encrypted-mode acknowledgment did not arrive; leave this boot single and inspect the logs"
