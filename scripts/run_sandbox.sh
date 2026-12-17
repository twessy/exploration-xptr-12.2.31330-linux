#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"
mkdir -p "$CDN_CACHE_DIR/.requests" "$LOG_DIR"
cdn_fetcher_pid=""
if [[ "$ENABLE_CDN_MIRROR" == 1 ]]; then
    { cat /etc/hosts; printf '127.0.0.1 level3.blizzard.com us.cdn.blizzard.com level3.ssl.blizzard.com\n'; } > "$CDN_HOSTS_FILE"
    python3 -I "$ROOT/scripts/cdn_host_fetcher.py" "$CDN_CACHE_DIR" >> "$LOG_DIR/cdn-fetcher.log" 2>&1 &
    cdn_fetcher_pid=$!
    printf '%s\n' "$cdn_fetcher_pid" > "$RUN_DIR/cdn-fetcher.pid"
fi
trap 'kill "$cdn_fetcher_pid" 2>/dev/null || true' EXIT INT TERM
unshare -Urnm bash "$ROOT/scripts/sandbox_inner.sh"
