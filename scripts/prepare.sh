#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/lib.sh"

need_command git
mkdir -p "$WORK_DIR"

checkout_source() {
    local repository=$1 commit=$2 destination=$3
    if [[ ! -d "$destination/.git" ]]; then
        [[ ! -e "$destination" ]] || die "$destination exists but is not a Git checkout"
        git clone --filter=blob:none "$repository" "$destination"
    fi
    actual=$(git -C "$destination" rev-parse HEAD)
    if [[ "$actual" != "$commit" ]]; then
        git -C "$destination" diff --quiet || die "$destination has local changes; use a clean checkout"
        git -C "$destination" diff --cached --quiet || die "$destination has staged changes; use a clean checkout"
        git -C "$destination" cat-file -e "$commit^{commit}" 2>/dev/null || git -C "$destination" fetch origin "$commit"
        git -C "$destination" checkout --detach "$commit"
    fi
}

apply_patch_once() {
    local source_dir=$1 patch=$2
    if git -C "$source_dir" apply --check "$patch" >/dev/null 2>&1; then
        git -C "$source_dir" apply "$patch"
        log "Applied $(basename "$patch")"
    elif git -C "$source_dir" apply --reverse --check "$patch" >/dev/null 2>&1; then
        log "$(basename "$patch") is already applied"
    else
        die "$(basename "$patch") does not apply cleanly to the pinned revision"
    fi
}

checkout_source "$TC_REPOSITORY" "$TC_BASE_COMMIT" "$TC_SOURCE_DIR"
apply_patch_once "$TC_SOURCE_DIR" "$ROOT/patches/trinitycore-633af188ab.patch"
schema_target="$TC_SOURCE_DIR/sql/updates/hotfixes/master/2026_12_09_00_hotfixes.sql"
if [[ ! -e "$schema_target" ]]; then
    cp "$ROOT/sql/2026_12_09_00_hotfixes.sql" "$schema_target"
elif ! cmp -s "$ROOT/sql/2026_12_09_00_hotfixes.sql" "$schema_target"; then
    die "$schema_target differs from the packaged schema update"
fi

checkout_source "$LAUNCHER_REPOSITORY" "$LAUNCHER_BASE_COMMIT" "$LAUNCHER_SOURCE_DIR"
apply_patch_once "$LAUNCHER_SOURCE_DIR" "$ROOT/patches/arctium-dd1df49-local.patch"

log "Pinned sources are ready. Next: bash scripts/build.sh"
