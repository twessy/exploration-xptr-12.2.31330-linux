#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"
[[ -p "$RUN_DIR/world.in" ]] || die "The world console FIFO is not available"
[[ $# -gt 0 ]] || die "Usage: bash scripts/console.sh 'reload game_tele'"
printf '%s\n' "$*" > "$RUN_DIR/world.in"
