#!/usr/bin/env bash
# Data-loss guards: a failed backup aborts the menu action before any target
# is replaced, and a cursor theme that already exists is backed up instead of
# being deleted unrecorded.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# --- backup failure through the real menu action path -----------------------
# menu_loop calls `menu_action "$choice" || warn ...`, which disables errexit
# for the whole action. backup_path must still abort before deleting the
# conflicting file, not merely signal a nonzero status callers can ignore.
mkdir -p "$work/repo/modules/kitty/.config/kitty" \
    "$work/home/.config/kitty" "$work/state"
printf 'DESCRIPTION="kitty"\nPACKAGES=()\nSERVICES=()\nREQUIRES=()\n' \
    >"$work/repo/modules/kitty/module.conf"
printf 'repo kitty\n' >"$work/repo/modules/kitty/.config/kitty/kitty.conf"
printf 'precious user config\n' >"$work/home/.config/kitty/kitty.conf"
printf 'blocker\n' >"$work/blocker"

cat >"$work/menu-backup-fail.sh" <<'EOF'
set -euo pipefail
ROOT="$1"
WORK="$2"
# shellcheck source=/dev/null
source "$ROOT/install.sh"
export DILL_DO_TS_DIR="$WORK/repo"
export REAL_HOME="$WORK/home" HOME="$WORK/home"
export STATE_DIR="$WORK/state" STATE_FILE="$WORK/state/managed.tsv"
export BACKUP_DIR="$WORK/blocker/backup"
export ASSUME_YES=1 DRY_RUN=0 VERBOSE=0 HOST_NAME=desktop GPU_PROFILE=software
mkdir -p "$STATE_DIR"
select_modules() { MODULES=(kitty); }
resolve_module_requirements() { :; }
maybe_create_snapshot() { :; }
load_module_conf() {
    DESCRIPTION=""
    PACKAGES=()
    SERVICES=()
    REQUIRES=()
    SYMLINKS=()
    # shellcheck source=/dev/null
    source "$1"
}
menu_action modules || warn "action finished with status $?"
EOF
out="$(bash "$work/menu-backup-fail.sh" "$ROOT" "$work" 2>&1)"
rc=$?
if ((rc != 0)) &&
    grep -q 'cannot create backup directory' <<<"$out" &&
    [[ "$(cat "$work/home/.config/kitty/kitty.conf")" == "precious user config" ]] &&
    [[ ! -L $work/home/.config/kitty/kitty.conf ]] &&
    [[ ! -e $work/blocker/backup ]]; then
    pass "a failed backup aborts the menu action without replacing the file"
else
    fail "menu backup failure: rc=$rc target=$(ls -l "$work/home/.config/kitty/kitty.conf" 2>&1) out=$out"
fi

# --- cursor theme replacement backs up the existing theme -------------------
cursor_repo="$work/cursor-repo"
mkdir -p "$cursor_repo/assets/cursors/demo" "$work/cursor-home/.local/share/icons/demo"
printf '[Icon Theme]\nName=Repo\n' >"$cursor_repo/assets/cursors/demo/index.theme"
printf '[Icon Theme]\nName=User\n' >"$work/cursor-home/.local/share/icons/demo/index.theme"
printf 'user file\n' >"$work/cursor-home/.local/share/icons/demo/extra.txt"

cursor_script="$work/cursor-check.sh"
cat >"$cursor_script" <<'EOF'
set -uo pipefail
ROOT="$1"
WORK="$2"
export DILL_DO_TS_DIR="$WORK/cursor-repo"
export REAL_HOME="$WORK/cursor-home"
export HOME="$REAL_HOME"
export BACKUP_DIR="$WORK/cursor-backup"
export STATE_DIR="$WORK/cursor-state"
export STATE_FILE="$STATE_DIR/managed.tsv"
export DRY_RUN=0 ASSUME_YES=1 VERBOSE=0 HOST_NAME=desktop
# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/cursor.sh"
if ! cursor_install_repo_theme demo; then
    exit 1
fi
if ! grep -q '^Name=Repo$' "$REAL_HOME/.local/share/icons/demo/index.theme"; then
    exit 1
fi
backup="$(awk -F'\t' -v p="$REAL_HOME/.local/share/icons/demo" \
    'NR==1{next} ($1=="moved"||$1=="created"||$1=="detached-link")&&$2==p{print $4} !($1=="moved"||$1=="created"||$1=="detached-link")&&$1==p{print $2}' "$BACKUP_DIR/manifest.tsv" | tail -1)"
[[ -n $backup && -f $backup/index.theme && -f $backup/extra.txt ]] || exit 1
EOF
out="$(bash "$cursor_script" "$ROOT" "$work" 2>&1)"
rc=$?
if ((rc == 0)); then
    pass "an existing cursor theme is backed up before replacement"
else
    fail "cursor theme backup: rc=$rc out=$out"
fi

# A failed backup keeps the existing cursor theme untouched.
mkdir -p "$work/cursor-repo/assets/cursors/demo2"
printf '[Icon Theme]\nName=User2\n' >"$work/cursor-repo/assets/cursors/demo2/index.theme"
mkdir -p "$work/cursor-home/.local/share/icons/demo2"
printf '[Icon Theme]\nName=Keep\n' >"$work/cursor-home/.local/share/icons/demo2/index.theme"
# shellcheck disable=SC2016 # values expand inside the child shell
out="$( ( export DILL_DO_TS_DIR="$work/cursor-repo" REAL_HOME="$work/cursor-home" \
    HOME="$work/cursor-home" BACKUP_DIR="$work/blocker/cursor-backup" \
    STATE_DIR="$work/cursor-state" \
    STATE_FILE="$work/cursor-state/managed.tsv" \
    DRY_RUN=0 ASSUME_YES=1 VERBOSE=0 HOST_NAME=desktop
    # shellcheck source=/dev/null
    source "$ROOT/lib/common.sh"
    # shellcheck source=/dev/null
    source "$ROOT/lib/cursor.sh"
    cursor_install_repo_theme demo2 ) 2>&1 )"
rc=$?
if ((rc != 0)) &&
    [[ "$(cat "$work/cursor-home/.local/share/icons/demo2/index.theme")" == *Name=Keep* ]]; then
    pass "a failed backup keeps the existing cursor theme in place"
else
    fail "cursor backup failure: rc=$rc theme=$(cat "$work/cursor-home/.local/share/icons/demo2/index.theme" 2>&1) out=$out"
fi

# --- protected XDG ancestors are followed, never detached -------------------
follow_check() {
    local rel="$1" target_rel="$2" home="$work/follow-home" ext="$work/follow-ext"
    local path
    rm -rf "$home" "$ext"
    mkdir -p "$home" "$ext"
    case "$rel" in
        .config) mkdir -p "$home"; ln -s "$ext" "$home/.config" ;;
        .local) ln -s "$ext" "$home/.local" ;;
        .local/share) mkdir -p "$home/.local"; ln -s "$ext" "$home/.local/share" ;;
        .local/bin) mkdir -p "$home/.local"; ln -s "$ext" "$home/.local/bin" ;;
    esac
    printf 'external\n' >"$ext/keep.conf"
    path="$home/$rel/$target_rel"
    out="$( ( export DILL_DO_TS_DIR="$work/repo" REAL_HOME="$home" HOME="$home" \
        BACKUP_DIR="$work/follow-backup" STATE_DIR="$work/follow-state" \
        STATE_FILE="$work/follow-state/managed.tsv" DRY_RUN=0 ASSUME_YES=1 VERBOSE=0
        # shellcheck source=/dev/null
        source "$ROOT/lib/common.sh"
        detach_symlinked_parents "$path" ) 2>&1 )"
    rc=$?
    if ((rc == 0)) && [[ -L $home/$rel ]] &&
        [[ "$(readlink "$home/$rel")" == "$ext" ]] &&
        [[ "$(cat "$ext/keep.conf")" == external ]]; then
        pass "symlinked ~/$rel is followed, not detached"
    else
        fail "follow ~/$rel: rc=$rc link=$(ls -ld "$home/$rel" 2>&1) out=$out"
    fi
}
follow_check .config keep.conf
follow_check .local share/keep.conf
follow_check .local/share keep.conf
follow_check .local/bin keep.conf

# --- a protected ancestor that resolves into the repo aborts -----------------
abort_check() {
    local rel="$1" target_rel="$2" home="$work/abort-home" repo="$work/repo"
    local path
    rm -rf "$home"
    mkdir -p "$home"
    rm -rf "$repo/.config" "$repo/.local"
    case "$rel" in
        .config) ln -s "$repo" "$home/.config" ;;
        .local) ln -s "$repo" "$home/.local" ;;
        .local/share) mkdir -p "$home/.local"; ln -s "$repo" "$home/.local/share" ;;
        .local/bin) mkdir -p "$home/.local"; ln -s "$repo" "$home/.local/bin" ;;
    esac
    path="$home/$rel/$target_rel"
    out="$( ( export DILL_DO_TS_DIR="$repo" REAL_HOME="$home" HOME="$home" \
        BACKUP_DIR="$work/abort-backup" STATE_DIR="$work/abort-state" \
        STATE_FILE="$work/abort-state/managed.tsv" DRY_RUN=0 ASSUME_YES=1 VERBOSE=0
        # shellcheck source=/dev/null
        source "$ROOT/lib/common.sh"
        detach_symlinked_parents "$path" ) 2>&1 )"
    rc=$?
    if ((rc != 0)) && grep -q 'resolves into the repository' <<<"$out" &&
        [[ -L $home/$rel ]] && [[ "$(readlink "$home/$rel")" == "$repo" ]] &&
        [[ ! -e $repo/$target_rel ]]; then
        pass "symlinked ~/$rel resolving into the repo aborts"
    else
        fail "abort ~/$rel: rc=$rc link=$(ls -ld "$home/$rel" 2>&1) target=$(ls -ld "$repo/$target_rel" 2>&1) out=$out"
    fi
}
abort_check .config keep.conf
abort_check .local share/keep.conf
abort_check .local/share keep.conf
abort_check .local/bin keep.conf

# --- psd's profile symlink is followed, not detached -------------------------
psd_home="$work/psd-home"
psd_runtime="$work/psd-runtime"
rm -rf "$psd_home" "$psd_runtime"
mkdir -p "$psd_home/.config/mozilla/firefox" "$psd_runtime/psd/dill-firefox-profile"
ln -s "$psd_runtime/psd/dill-firefox-profile" \
    "$psd_home/.config/mozilla/firefox/profile"
printf 'live\n' >"$psd_runtime/psd/dill-firefox-profile/user.js"
out="$( ( export DILL_DO_TS_DIR="$work/repo" REAL_HOME="$psd_home" HOME="$psd_home" \
    XDG_RUNTIME_DIR="$psd_runtime" \
    BACKUP_DIR="$work/psd-backup" STATE_DIR="$work/psd-state" \
    STATE_FILE="$work/psd-state/managed.tsv" DRY_RUN=0 ASSUME_YES=1 VERBOSE=0
    # shellcheck source=/dev/null
    source "$ROOT/lib/common.sh"
    detach_symlinked_parents \
        "$psd_home/.config/mozilla/firefox/profile/chrome/userContent.css" ) 2>&1 )"
rc=$?
if ((rc == 0)) &&
    [[ -L $psd_home/.config/mozilla/firefox/profile ]] &&
    [[ "$(readlink "$psd_home/.config/mozilla/firefox/profile")" == \
        "$psd_runtime/psd/dill-firefox-profile" ]] &&
    [[ "$(cat "$psd_runtime/psd/dill-firefox-profile/user.js")" == live ]]; then
    pass "a psd profile symlink is followed, not detached"
else
    fail "psd profile symlink: rc=$rc link=$(ls -ld "$psd_home/.config/mozilla/firefox/profile" 2>&1) out=$out"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
