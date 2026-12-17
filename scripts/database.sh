#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

ensure_database
for required in auth.account auth.build_info auth.build_auth_key auth.realmlist world.game_tele characters.characters hotfixes.tact_key; do
    schema=${required%%.*}
    table=${required#*.}
    present=$(mysql_local -N -e "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$schema' AND TABLE_NAME='$table'")
    [[ "$present" == 1 ]] || die "Missing $required. Complete the normal TrinityCore database and hotfix-data setup first."
done
mysql_local < "$ROOT/sql/sandbox.sql"
log "Applied the loopback realm and build-$CLIENT_BUILD settings"
