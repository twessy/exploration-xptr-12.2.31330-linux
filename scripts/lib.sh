#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../config/paths.conf
source "$ROOT/config/paths.conf"
if [[ -f "$ROOT/config/local.conf" ]]; then
    # shellcheck source=../config/local.conf
    source "$ROOT/config/local.conf"
fi

export MIDNIGHT_ROOT WORK_DIR TC_SOURCE_DIR TC_BUILD_DIR LAUNCHER_SOURCE_DIR
export LAUNCHER_EXE SERVER_DIR BIN_DIR BNET_CERT_FILE BNET_KEY_FILE WOW_ROOT WOW_PRODUCT WOW_PRODUCT_DIR
export WOW_BINARY GAME_DATA_DIR RUN_DIR LOG_DIR DATA_DIR DB_DIR DB_SOCKET
export DB_PID_FILE DB_USER DB_PASSWORD WINEPREFIX MARIADB_BASEDIR MARIADB_BIN
export CDN_CACHE_DIR CDN_HOSTS_FILE ENABLE_CDN_MIRROR BUILD_INFO_OVERLAY
export MARIADB_ADMIN_BIN MARIADBD_BIN XDOTOOL_BIN XCLIP_BIN WINE_BIN
export WINESERVER_BIN RADV_ICD LOCAL_ACCOUNT LOCAL_EMAIL LOCAL_PASSWORD
export WORLD_ENTRY_DELAY LOGIN_SETTLE EEM_TARGET EEM_PRESEND_MS CLIENT_BUILD
export MIDNIGHT_XDOTOOL="$XDOTOOL_BIN"

log() { printf '[%s] %s\n' "$(date +%T)" "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }
need_file() { [[ -f "$1" ]] || die "Required file is missing: $1"; }
need_dir() { [[ -d "$1" ]] || die "Required directory is missing: $1"; }
need_command() { command -v "$1" >/dev/null 2>&1 || die "Required command is missing: $1"; }

mysql_local() {
    "$MARIADB_BIN" --socket="$DB_SOCKET" -u"$DB_USER" ${DB_PASSWORD:+--password="$DB_PASSWORD"} "$@"
}

ensure_database() {
    need_file "$MARIADBD_BIN"
    need_file "$MARIADB_ADMIN_BIN"
    mkdir -p "$DB_DIR" "$LOG_DIR"
    if ! "$MARIADB_ADMIN_BIN" --socket="$DB_SOCKET" -u"$DB_USER" ${DB_PASSWORD:+--password="$DB_PASSWORD"} ping >/dev/null 2>&1; then
        if [[ ! -d "$DB_DIR/data/mysql" ]]; then
            need_command mariadb-install-db
            mariadb-install-db --basedir="$MARIADB_BASEDIR" --datadir="$DB_DIR/data" \
                --auth-root-authentication-method=normal --skip-test-db >/dev/null
        fi
        setsid nohup "$MARIADBD_BIN" --basedir="$MARIADB_BASEDIR" \
            --datadir="$DB_DIR/data" --socket="$DB_SOCKET" --pid-file="$DB_PID_FILE" \
            --log-error="$LOG_DIR/mariadb.log" --skip-networking >/dev/null 2>&1 &
    fi
    for _ in {1..60}; do
        "$MARIADB_ADMIN_BIN" --socket="$DB_SOCKET" -u"$DB_USER" ${DB_PASSWORD:+--password="$DB_PASSWORD"} ping >/dev/null 2>&1 && return 0
        sleep 1
    done
    die "MariaDB did not become ready; see $LOG_DIR/mariadb.log"
}

validate_paths() {
    [[ "$WOW_PRODUCT_DIR" = /* ]] || die "WOW_PRODUCT_DIR must be an absolute path"
    [[ -n "$WOW_ROOT" ]] || die "Set WOW_ROOT in config/local.conf"
    [[ -n "$GAME_DATA_DIR" ]] || die "Set GAME_DATA_DIR in config/local.conf"
    need_file "$WOW_PRODUCT_DIR/$WOW_BINARY"
    need_file "$LAUNCHER_EXE"
    need_file "$BIN_DIR/worldserver"
    need_file "$BIN_DIR/bnetserver"
    need_file "$XDOTOOL_BIN"
    need_file "$XCLIP_BIN"
    need_file "$WINE_BIN"
    need_file "$WINESERVER_BIN"
    need_file "$RADV_ICD"
    for component in dbc maps vmaps gt; do
        need_dir "$GAME_DATA_DIR/$component"
    done
    need_file "$SERVER_DIR/etc/worldserver.conf"
    need_file "$SERVER_DIR/etc/bnetserver.conf"
    need_file "$BNET_CERT_FILE"
    need_file "$BNET_KEY_FILE"
}
