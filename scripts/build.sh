#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

need_command cmake
need_dir "$TC_SOURCE_DIR"
cmake -S "$TC_SOURCE_DIR" -B "$TC_BUILD_DIR" -G Ninja \
    -DCMAKE_BUILD_TYPE=RelWithDebInfo \
    -DCMAKE_INSTALL_PREFIX="$SERVER_DIR" \
    -DSCRIPTS=static -DTOOLS=ON -DWITH_WARNINGS=OFF
cmake --build "$TC_BUILD_DIR" --target worldserver bnetserver --parallel "$BUILD_JOBS"
log "Server binaries: $BIN_DIR"

if [[ "${BUILD_LAUNCHER:-0}" == 1 ]]; then
    need_command dotnet
    need_dir "$LAUNCHER_SOURCE_DIR"
    dotnet publish "$LAUNCHER_SOURCE_DIR/src/Arctium.WoW.Launcher.csproj" \
        --runtime win-x64 --configuration Release --self-contained \
        -p:Platform=x64 --output "$(dirname "$LAUNCHER_EXE")"
    need_file "$LAUNCHER_EXE"
    log "Launcher binary: $LAUNCHER_EXE"
fi
