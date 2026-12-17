#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

ip link set lo up
mkdir -p "$LOG_DIR" "$RUN_DIR"
cdn_server_pid=""
if [[ "$ENABLE_CDN_MIRROR" == 1 ]]; then
    mount --make-rprivate / 2>/dev/null || true
    mount --bind "$CDN_HOSTS_FILE" /etc/hosts
    python3 -I "$ROOT/scripts/cdn_mirror_server.py" "$CDN_CACHE_DIR" 80 >> "$LOG_DIR/cdn-server.log" 2>&1 &
    cdn_server_pid=$!
fi
if [[ -n "$BUILD_INFO_OVERLAY" ]]; then
    need_file "$BUILD_INFO_OVERLAY"
    need_file "$WOW_ROOT/.build.info"
    mount --bind "$BUILD_INFO_OVERLAY" "$WOW_ROOT/.build.info"
fi
: > "$LOG_DIR/worldserver.log"
: > "$LOG_DIR/bnetserver.log"
: > "$LOG_DIR/client-launcher.log"
rm -f "$RUN_DIR/world.in" "$RUN_DIR/bnet.in" "$RUN_DIR/client.ready"
mkfifo "$RUN_DIR/world.in" "$RUN_DIR/bnet.in"
exec 3<>"$RUN_DIR/world.in"
exec 4<>"$RUN_DIR/bnet.in"

export WINEPREFIX
export WINEDEBUG="${WINEDEBUG:--all}"
export WINEDLLOVERRIDES="mscoree,mshtml=;dxgi=b;d3d12=b"
export VK_ICD_FILENAMES="$RADV_ICD"
export WOW_SKIP_NONSELF_OBJECTS=1
export WOW_PLAYER_FLAG_BYTE=1
export WOW_122_DIRECT_NEW_WORLD=1

world_pid=""
bnet_pid=""
launcher_pid=""
cleanup() {
    result=$?
    trap - EXIT INT TERM
    if [[ -n "$world_pid" ]] && kill -0 "$world_pid" 2>/dev/null; then
        printf 'server shutdown 0\n' >&3 || true
        for _ in {1..30}; do
            kill -0 "$world_pid" 2>/dev/null || break
            sleep 1
        done
        kill "$world_pid" 2>/dev/null || true
    fi
    [[ -z "$bnet_pid" ]] || kill "$bnet_pid" 2>/dev/null || true
    [[ -z "$launcher_pid" ]] || kill "$launcher_pid" 2>/dev/null || true
    [[ -z "$cdn_server_pid" ]] || kill "$cdn_server_pid" 2>/dev/null || true
    "$WINESERVER_BIN" -k >/dev/null 2>&1 || true
    wait >/dev/null 2>&1 || true
    exit "$result"
}
trap cleanup EXIT INT TERM
printf '%s\n' "$$" > "$RUN_DIR/namespace.pid"

cd "$BIN_DIR"
./bnetserver -c "$SERVER_DIR/etc/bnetserver.conf" <&4 >> "$LOG_DIR/bnetserver.log" 2>&1 &
bnet_pid=$!
printf '%s\n' "$bnet_pid" > "$RUN_DIR/bnet.pid"
./worldserver -c "$SERVER_DIR/etc/worldserver.conf" <&3 >> "$LOG_DIR/worldserver.log" 2>&1 &
world_pid=$!
printf '%s\n' "$world_pid" > "$RUN_DIR/world.pid"

ready=0
for _ in {1..180}; do
    if grep -q 'World initialized' "$LOG_DIR/worldserver.log" 2>/dev/null; then
        ready=1
        break
    fi
    kill -0 "$world_pid" 2>/dev/null || break
    sleep 1
done
[[ "$ready" == 1 ]] || die "Worldserver did not become ready; see $LOG_DIR/worldserver.log"

printf 'bnetaccount create %s %s\n' "$LOCAL_EMAIL" "$LOCAL_PASSWORD" >&3
game_account=""
for _ in {1..30}; do
    game_account=$(mysql_local -N -e "SELECT a.username FROM auth.account a JOIN auth.battlenet_accounts b ON a.battlenet_account=b.id WHERE b.email=UPPER('$LOCAL_EMAIL') LIMIT 1")
    [[ -n "$game_account" ]] && break
    sleep 1
done
[[ -n "$game_account" ]] || die "Could not create the synthetic local account"
printf 'account set gmlevel %s 3 -1\n' "$game_account" >&3
printf 'account set addon %s 11\n' "$game_account" >&3
sleep 2
mysql_local < "$ROOT/sql/explorer_seed.sql"
printf 'reload game_tele\n' >&3
sleep 2

{
    printf 'opcodeprobe 2852126720 3\n'
    printf 'opcodeprobe 2852126724 %s\n' "$EEM_PRESEND_MS"
    sed 's/#.*//' "$ROOT/config/opcodes-12.2.map" | grep -E '^\s*opcodeprobe' || true
} >&3
sleep 2

cd "$WOW_ROOT"
client_windows_path="Z:$WOW_PRODUCT_DIR"
"$WINE_BIN" "$LAUNCHER_EXE" --path "$client_windows_path" --binary "$WOW_BINARY" \
    --dev --skip -d3d12 -windowed -noerrorpopups -nosound -console \
    >> "$LOG_DIR/client-launcher.log" 2>&1 &
launcher_pid=$!
printf '%s\n' "$launcher_pid" > "$RUN_DIR/launcher.pid"
: > "$RUN_DIR/client.ready"
wait "$world_pid"
