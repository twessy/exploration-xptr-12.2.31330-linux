#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

[[ -n "$GAME_DATA_DIR" ]] || die "Set GAME_DATA_DIR in config/local.conf"
need_dir "$TC_SOURCE_DIR"
need_file "$MARIADB_BIN"
need_file "$BNET_CERT_FILE"
need_file "$BNET_KEY_FILE"
mkdir -p "$SERVER_DIR/etc" "$DATA_DIR" "$LOG_DIR" "$RUN_DIR"

for component in dbc maps vmaps gt; do
    need_dir "$GAME_DATA_DIR/$component"
    if [[ -L "$DATA_DIR/$component" ]]; then
        [[ "$(readlink -f "$DATA_DIR/$component")" == "$(readlink -f "$GAME_DATA_DIR/$component")" ]] || die "$DATA_DIR/$component points to different data"
    elif [[ -e "$DATA_DIR/$component" ]]; then
        need_dir "$DATA_DIR/$component"
    else
        ln -s "$GAME_DATA_DIR/$component" "$DATA_DIR/$component"
    fi
done

export ROOT
python3 - <<'PY'
import os
from pathlib import Path
import re

root = Path(os.environ['ROOT'])
source = Path(os.environ['TC_SOURCE_DIR'])
server = Path(os.environ['SERVER_DIR'])
db_socket = os.environ['DB_SOCKET']
db_user = os.environ['DB_USER']
db_password = os.environ['DB_PASSWORD']
mysql = os.environ['MARIADB_BIN']

def database(name):
    return f'.;{db_socket};{db_user};{db_password};{name}'

def render(source_file, destination, replacements):
    text = source_file.read_text()
    for key, value in replacements.items():
        formatted = value if value in {'0', '1'} else f'"{value}"'
        text, count = re.subn(rf'(?m)^{re.escape(key)}\s*=.*$', f'{key} = {formatted}', text)
        if count != 1:
            raise RuntimeError(f'Expected exactly one {key} setting in {source_file}, found {count}')
    destination.write_text(text)

world = {
    'DataDir': os.environ['DATA_DIR'],
    'LogsDir': os.environ['LOG_DIR'],
    'LoginDatabaseInfo': database('auth'),
    'WorldDatabaseInfo': database('world'),
    'CharacterDatabaseInfo': database('characters'),
    'HotfixDatabaseInfo': database('hotfixes'),
    'BindIP': '127.0.0.1',
    'SourceDirectory': os.environ['TC_SOURCE_DIR'],
    'BuildDirectory': os.environ['TC_BUILD_DIR'],
    'MySQLExecutable': mysql,
    'mmap.enablePathFinding': '0',
    'vmap.enableLOS': '0',
    'vmap.enableHeight': '0',
    'vmap.enableIndoorCheck': '0',
    'PacketLogFile': '',
    'CharacterCreating.DisableAlliedRaceAchievementRequirement': '1',
    'AllowLoggingIPAddressesInDatabase': '0',
    'Sandbox.SkipClientProof': '1',
}
render(source / 'src/server/worldserver/worldserver.conf.dist', server / 'etc/worldserver.conf', world)

bnet = {
    'LogsDir': os.environ['LOG_DIR'],
    'BindIP': '127.0.0.1',
    'CertificatesFile': os.environ['BNET_CERT_FILE'],
    'PrivateKeyFile': os.environ['BNET_KEY_FILE'],
    'PrivateKeyPassword': '',
    'SourceDirectory': os.environ['TC_SOURCE_DIR'],
    'MySQLExecutable': mysql,
    'LoginDatabaseInfo': database('auth'),
    'AllowLoggingIPAddressesInDatabase': '0',
    'Updates.EnableDatabases': '1',
}
render(source / 'src/server/bnetserver/bnetserver.conf.dist', server / 'etc/bnetserver.conf', bnet)
PY

log "Configuration written to $SERVER_DIR/etc"
