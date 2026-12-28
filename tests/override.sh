#!/usr/bin/env bash
# File override helper and dock layout surface (task 216, ADR 0011):
# precedence, seed-once + base hash, drift warning, atomic publish replacing
# a stow symlink (repo untouched, mode 0644), shadow-check hits, dock
# migration ask-and-seed (untouched live copy vs upstream change vs no tty),
# monitor-profiles set-layout repo-clean + dry-run, dry-run listing, and
# uninstall behavior (overrides preserved, published target kept/removed).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

export HOME="$work/home"
export XDG_CONFIG_HOME="$work/config"
export XDG_STATE_HOME="$work/state"
export XDG_DATA_HOME="$work/data"
export XDG_CACHE_HOME="$work/cache"
mkdir -p "$HOME" "$XDG_CONFIG_HOME/hypr" "$work/tmp" "$work/bin"

# Fixture repository with hosts/desktop bases under git so migration rules
# can be exercised on tracked files.
export DILL_DO_TS_DIR="$work/repo"
mkdir -p "$DILL_DO_TS_DIR/hosts/desktop"
git -C "$DILL_DO_TS_DIR" init -q
printf 'DOCK_LAYOUT=right\n' >"$DILL_DO_TS_DIR/hosts/desktop/monitor-profiles.conf"
printf 'MON_COUNT=1\nMON_NAME=(eDP-1)\n' >"$DILL_DO_TS_DIR/hosts/desktop/monitors.conf.sh"
printf 'input {\n}\n' >"$DILL_DO_TS_DIR/hosts/desktop/input.lua"
printf 'CURSOR_THEME="repo"\nCURSOR_SIZE=24\n' >"$DILL_DO_TS_DIR/hosts/desktop/cursor.conf"
git -C "$DILL_DO_TS_DIR" add hosts
git -C "$DILL_DO_TS_DIR" -c user.email=test@example.invalid -c user.name=test commit -qm base

REAL_HOME="$work/home"
STATE_DIR="$XDG_STATE_HOME/dill-do-ts"
STATE_FILE="$STATE_DIR/managed.tsv"
BACKUP_DIR="$HOME/.dill-do-ts-backup/run"
DRY_RUN=0
ASSUME_YES=0
VERBOSE=0
HOST_NAME=desktop
export REAL_HOME ASSUME_YES VERBOSE HOST_NAME DRY_RUN
mkdir -p "$STATE_DIR"

# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/override.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/dock.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/restore.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/uninstall.sh"

digest_of() { sha256sum -- "$1" | cut -d' ' -f1; }
reset_state() {
    rm -rf "$XDG_STATE_HOME" "$XDG_CONFIG_HOME"
    mkdir -p "$XDG_STATE_HOME" "$XDG_CONFIG_HOME/hypr" "$STATE_DIR"
}
# Prompt stub: logs the prompt and answers from PROMPT_ANSWER.
prompt_log="$work/prompts.log"
# shellcheck disable=SC2329 # called indirectly by override_migrate_host_file
tui_confirm() {
    printf '%s\n' "$*" >>"$prompt_log"
    [[ ${PROMPT_ANSWER:-no} == yes ]]
}

# --- precedence and read-only report ------------------------------------------------
reset_state
base="$(override_base monitor-profiles.conf)"
src="$(override_source monitor-profiles.conf)"
if [[ $src == "$base" && $src == "$DILL_DO_TS_DIR/hosts/desktop/monitor-profiles.conf" ]]; then
    pass "without an override the winning source is the hosts base"
else
    fail "base resolution wrong: $src"
fi
printf 'DOCK_LAYOUT=left\n' | override_write monitor-profiles.conf >/dev/null
src="$(override_source monitor-profiles.conf)"
ov="$(override_path monitor-profiles.conf)"
if [[ $src == "$ov" ]]; then
    pass "an override takes precedence over the hosts base"
else
    fail "override precedence wrong: $src"
fi
rm -rf "$XDG_STATE_HOME"
rm -rf "$XDG_CONFIG_HOME"; mkdir -p "$XDG_CONFIG_HOME/hypr"
out="$(override_report 2>&1)"
if [[ ! -e $XDG_STATE_HOME ]] && [[ $out == *"override source: monitor-profiles.conf <- $base (repo base)"* ]]; then
    pass "override_report lists the winning source and creates no state directory"
else
    fail "override_report wrong (state exists: $(ls -d "$XDG_STATE_HOME" 2>/dev/null)): $out"
fi

# --- seed-once, sidecar hash, empty input, drift ----------------------------------------
reset_state
base_digest="$(digest_of "$DILL_DO_TS_DIR/hosts/desktop/input.lua")"
printf 'first\n' | override_write input.lua >/dev/null
ov="$(override_path input.lua)"
if [[ -f $ov && $(cat "$ov") == first && $(cat "$(override_hash_path input.lua)") == "$base_digest" ]]; then
    pass "override_write stores the content and the base hash beside it"
else
    fail "override_write wrong: ov=$(cat "$ov" 2>/dev/null) hash=$(cat "$(override_hash_path input.lua)" 2>/dev/null)"
fi
printf 'second\n' | override_write input.lua >/dev/null
if [[ $(cat "$ov") == second && $(cat "$(override_hash_path input.lua)") == "$base_digest" ]]; then
    pass "a second write replaces the content but keeps the seeded base hash"
else
    fail "seed-once broken: $(cat "$ov") / $(cat "$(override_hash_path input.lua)")"
fi
printf '' | override_write input.lua >/dev/null 2>&1; rc=$?
if ((rc != 0)) && [[ $(cat "$ov") == second ]]; then
    pass "empty input is refused and leaves the override untouched"
else
    fail "empty input handling wrong (rc=$rc, content=$(cat "$ov"))"
fi
if override_seed input.lua "$DILL_DO_TS_DIR/hosts/desktop/cursor.conf" >/dev/null 2>&1; then
    fail "override_seed overwrote an existing override"
elif [[ $(cat "$ov") == second ]]; then
    pass "override_seed refuses to overwrite an existing override"
else
    fail "existing override changed"
fi
printf 'upstream tuned\n' >"$DILL_DO_TS_DIR/hosts/desktop/input.lua"
out="$(override_report 2>&1)"
if override_base_changed input.lua && [[ $out == *"shadows an upstream change"* ]]; then
    pass "upstream base drift is detected and warned by override_report"
else
    fail "drift warning missing: $out"
fi
# Drift also fires when a base appears after a "-" seed.
printf 'CURSOR_THEME="mine"\n' | override_write cursor.conf >/dev/null
rm -f "$DILL_DO_TS_DIR/hosts/desktop/cursor.conf"
printf 'CURSOR_THEME="mine"\n' | override_write cursor.conf >/dev/null
hash_file="$(override_hash_path cursor.conf)"
cat >"$hash_file" <<'EOF'
-
EOF
printf 'CURSOR_THEME="appeared"\n' >"$DILL_DO_TS_DIR/hosts/desktop/cursor.conf"
if override_base_changed cursor.conf; then
    pass "a base that appeared after a - seed counts as drift"
else
    fail "appearing base was not treated as drift"
fi
git -C "$DILL_DO_TS_DIR" checkout -q HEAD -- hosts/desktop/input.lua hosts/desktop/cursor.conf

# --- publish replaces a stow symlink atomically and never writes the repo --------
reset_state
repo_target="$DILL_DO_TS_DIR/modules-file"
printf 'repo original\n' >"$repo_target"
ln -s "$repo_target" "$XDG_CONFIG_HOME/hypr/input.lua"
printf 'override input\n' | override_write input.lua >/dev/null
override_publish input.lua >/dev/null
live="$XDG_CONFIG_HOME/hypr/input.lua"
if [[ ! -L $live && -f $live && $(cat "$live") == 'override input' ]] \
    && [[ $(cat "$repo_target") == 'repo original' ]]; then
    pass "publish replaces the stow symlink with a regular file; the repo file is untouched"
else
    fail "publish wrong: link=$([[ -L $live ]] && echo yes || echo no) content=$(cat "$live" 2>/dev/null) repo=$(cat "$repo_target")"
fi
if [[ $(stat -c %a "$live") == 644 ]] && ! compgen -G "$XDG_CONFIG_HOME/hypr/.input.lua.tmp.*" >/dev/null; then
    pass "published file has mode 0644 and no temp file is left behind"
else
    fail "published mode/temp wrong: mode=$(stat -c %a "$live")"
fi
journal_log="$work/journal.log"
: >"$journal_log"
had_journal=0
if declare -F snapshot_journal_path >/dev/null 2>&1; then
    orig_journal="$(declare -f snapshot_journal_path)"
    had_journal=1
fi
had_parents=0
if declare -F snapshot_make_parents >/dev/null 2>&1; then
    orig_parents="$(declare -f snapshot_make_parents)"
    had_parents=1
fi
snapshot_journal_path() { printf 'journal %s\n' "$*" >>"$journal_log"; }
snapshot_make_parents() { return 0; }
override_publish input.lua >/dev/null
if ((had_journal)); then eval "$orig_journal"; else unset -f snapshot_journal_path; fi
if ((had_parents)); then eval "$orig_parents"; else unset -f snapshot_make_parents; fi
if [[ ! -s $journal_log && $(cat "$live") == 'override input' ]]; then
    pass "publishing an identical regular target skips the journal and rewrite"
else
    fail "identical publish still journaled or rewrote: $(cat "$journal_log")"
fi
DRY_RUN=1
printf 'x\n' >"$DILL_DO_TS_DIR/hosts/desktop/input.lua"
out="$(override_publish input.lua 2>&1)"
DRY_RUN=0
if [[ $out == *"[dry-run] publish"* && $(cat "$live") == 'override input' ]]; then
    pass "publish respects dry-run"
else
    fail "publish dry-run wrong: $out / $(cat "$live")"
fi
git -C "$DILL_DO_TS_DIR" checkout -q HEAD -- hosts/desktop/input.lua

# --- shadow check ---------------------------------------------------------------------
reset_state
gui="$XDG_CONFIG_HOME/hypr/hyprland-gui.lua"
cat >"$gui" <<'EOF'
hl.config({ input = { follow_mouse = 2 } })
hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
hl.workspace_rule({ workspace = "1", monitor = "eDP-1", persistent = true })
hl.env("XCURSOR_THEME", "hyprcursor")
EOF
out="$(override_shadow_check input.lua 2>&1)"; rc=$?
if ((rc == 0)) && [[ $out == *"will be masked"* ]]; then
    pass "shadow check warns for a global input key in hyprland-gui.lua"
else
    fail "input shadow check wrong (rc=$rc): $out"
fi
printf 'hl.device({ name = "mouse", sensitivity = 0.2 })\n' >"$gui"
if ! override_shadow_check input.lua >/dev/null 2>&1; then
    pass "per-device hl.device input is never treated as an overlap"
else
    fail "per-device input counted as overlap"
fi
cat >"$gui" <<'EOF'
hl.monitor({ output = "HDMI-A-1", mode = "2560x1440@60", position = "0x0", scale = 1 })
EOF
if ! override_shadow_check monitors.conf.sh >/dev/null 2>&1; then
    pass "a monitor key for an output this host does not own is not an overlap"
else
    fail "foreign output counted as overlap"
fi
cat >"$gui" <<'EOF'
hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
EOF
if override_shadow_check monitors.conf.sh >/dev/null 2>&1; then
    pass "a monitor key for an owned output is reported"
else
    fail "owned output overlap missed"
fi
cat >"$gui" <<'EOF'
hl.workspace_rule({ workspace = "1", monitor = "eDP-1", persistent = true })
EOF
if override_shadow_check monitors.conf.sh >/dev/null 2>&1; then
    pass "a workspace_rule for an owned output is reported"
else
    fail "workspace_rule overlap missed"
fi
printf 'MON_COUNT=0\n' >"$DILL_DO_TS_DIR/hosts/desktop/monitors.conf.sh"
if override_shadow_check monitors.conf.sh >/dev/null 2>&1; then
    pass "a monitors preset without MON_NAME falls back to any monitor rule"
else
    fail "empty MON_NAME fallback missed"
fi
git -C "$DILL_DO_TS_DIR" checkout -q HEAD -- hosts/desktop/monitors.conf.sh
cat >"$gui" <<'EOF'
hl.env("HYPRCURSOR_THEME", "hyprcursor")
EOF
if override_shadow_check cursor.conf >/dev/null 2>&1; then
    pass "a cursor theme env line is reported"
else
    fail "cursor overlap missed"
fi
if ! override_shadow_check monitor-profiles.conf >/dev/null 2>&1; then
    pass "monitor-profiles.conf never overlaps HyprMod"
else
    fail "monitor-profiles.conf reported as overlap"
fi
rm -f "$gui"
if ! override_shadow_check input.lua >/dev/null 2>&1; then
    pass "no hyprland-gui.lua means no overlap"
else
    fail "missing overlay reported as overlap"
fi

# --- dock migration and publish -------------------------------------------------------
reset_state
live="$XDG_CONFIG_HOME/hypr/monitor-profiles.conf"
base="$DILL_DO_TS_DIR/hosts/desktop/monitor-profiles.conf"
: >"$prompt_log"
install_dock_conf >/dev/null
if ! compgen -G "$(override_path monitor-profiles.conf)" >/dev/null \
    && cmp -s "$live" "$base" && [[ ! -s $prompt_log ]]; then
    pass "a first install copies the repo dock layout without an override or prompt"
else
    fail "first dock install wrong: live=$(cat "$live" 2>/dev/null) prompts=$(cat "$prompt_log")"
fi
# The installed copy matches the managed row; an upstream base change under
# ASSUME_YES must copy the new base without asking.
printf 'DOCK_LAYOUT=left\n' >"$base"
ASSUME_YES=1 install_dock_conf >/dev/null
if [[ ! -e $(override_path monitor-profiles.conf) ]] && [[ $(cat "$live") == 'DOCK_LAYOUT=left' ]] \
    && [[ ! -s $prompt_log ]]; then
    pass "an untouched installed copy follows an upstream base change without asking (ASSUME_YES)"
else
    fail "upstream base change wrong: live=$(cat "$live" 2>/dev/null) ov=$(ls "$(override_dir)" 2>/dev/null) prompts=$(cat "$prompt_log")"
fi
# Live differs from both the base and the install row: declined/no tty
# overwrites it with the repo base after a backup, no override.
printf 'DOCK_LAYOUT=mirror\n' >"$live"
rm -rf "$BACKUP_DIR"
: >"$prompt_log"
PROMPT_ANSWER=no install_dock_conf >"$work/dock-nodecline.log" 2>&1
if [[ ! -e $(override_path monitor-profiles.conf) ]] && [[ $(cat "$live") == 'DOCK_LAYOUT=left' ]] \
    && [[ -s $prompt_log ]] \
    && grep -rqF 'DOCK_LAYOUT=mirror' "$BACKUP_DIR" 2>/dev/null; then
    pass "declining adoption (or no tty) backs up the live file and writes the repo base, no override"
else
    fail "declined migration wrong: live=$(cat "$live" 2>/dev/null) prompts=$(cat "$prompt_log") backup=$(grep -rF 'DOCK_LAYOUT=mirror' "$BACKUP_DIR" 2>/dev/null | head -1)"
fi
# Ask accepted: seeds the override from the live file with the repo base hash.
reset_state
live="$XDG_CONFIG_HOME/hypr/monitor-profiles.conf"
mkdir -p "$(dirname "$live")"
printf 'DOCK_LAYOUT=mirror\n' >"$live"
rm -rf "$BACKUP_DIR"
: >"$prompt_log"
PROMPT_ANSWER=yes install_dock_conf >/dev/null 2>&1
ov="$(override_path monitor-profiles.conf)"
if [[ -f $ov && $(cat "$ov") == 'DOCK_LAYOUT=mirror' \
    && $(cat "$(override_hash_path monitor-profiles.conf)") == "$(digest_of "$base")" \
    && $(cat "$live") == 'DOCK_LAYOUT=mirror' ]] && [[ -s $prompt_log ]]; then
    pass "accepting adoption seeds the override from live with the base hash and publishes it"
else
    fail "adopted migration wrong: ov=$(cat "$ov" 2>/dev/null) hash=$(cat "$(override_hash_path monitor-profiles.conf)" 2>/dev/null) live=$(cat "$live" 2>/dev/null)"
fi
# An empty live file cannot be adopted (empty overrides are refused): the
# accepted prompt must not silently overwrite it with the repo base.
reset_state
live="$XDG_CONFIG_HOME/hypr/monitor-profiles.conf"
mkdir -p "$(dirname "$live")"
: >"$live"
PROMPT_ANSWER=yes install_dock_conf >/dev/null 2>&1; rc=$?
if ((rc != 0)) && [[ ! -s $live && ! -e $(override_path monitor-profiles.conf) ]]; then
    pass "a failed adoption seed warns and leaves the live file untouched"
else
    fail "failed adoption seed clobbered live (rc=$rc, size=$(stat -c %s "$live" 2>/dev/null), ov=$(ls "$(override_dir)" 2>/dev/null))"
fi
# Existing override: install publishes it and never asks or copies the base.
printf 'DOCK_LAYOUT=left\n' >"$base"
printf 'DOCK_LAYOUT=ask\n' | override_write monitor-profiles.conf >/dev/null
: >"$prompt_log"
install_dock_conf >/dev/null
if [[ $(cat "$live") == 'DOCK_LAYOUT=ask' ]] && [[ ! -s $prompt_log ]]; then
    pass "an existing override is published and the repo base is never copied or asked about"
else
    fail "existing override path wrong: live=$(cat "$live" 2>/dev/null) prompts=$(cat "$prompt_log")"
fi
# Dry-run creates no override and does not write live.
reset_state
live="$XDG_CONFIG_HOME/hypr/monitor-profiles.conf"
mkdir -p "$(dirname "$live")"
printf 'DOCK_LAYOUT=mirror\n' >"$live"
DRY_RUN=1
out="$(install_dock_conf 2>&1)"
DRY_RUN=0
if [[ ! -e $(override_path monitor-profiles.conf) && $(cat "$live") == 'DOCK_LAYOUT=mirror' ]] \
    && [[ $out == *"[dry-run]"* ]]; then
    pass "dry-run dock install creates no override and leaves live untouched"
else
    fail "dry-run dock install wrote state: $out"
fi
git -C "$DILL_DO_TS_DIR" checkout -q HEAD -- hosts/desktop/monitor-profiles.conf

# --- set-layout writes an override, repo stays clean, survives reinstall ----------------
layout_home="$work/layout-home"
layout_cfg="$work/layout-config"
layout_state="$work/layout-state"
mkdir -p "$layout_home"
git_before="$(git -C "$ROOT" status --porcelain -- hosts)"
env HOME="$layout_home" XDG_CONFIG_HOME="$layout_cfg" XDG_STATE_HOME="$layout_state" \
    XDG_DATA_HOME="$layout_home/.local/share" XDG_CACHE_HOME="$layout_home/.cache" \
    HOST_NAME=desktop \
    bash "$ROOT/modules/monitor-profiles/.local/bin/dill-do-ts/monitor-profiles.sh" set-layout left \
    >"$work/set-layout.log" 2>&1; rc=$?
layout_ov="$layout_state/dill-do-ts/overrides/monitor-profiles.conf"
layout_live="$layout_cfg/hypr/monitor-profiles.conf"
layout_base="$ROOT/hosts/desktop/monitor-profiles.conf"
if ((rc == 0)) && [[ -f $layout_ov && -f $layout_live && ! -L $layout_live ]] \
    && grep -qF 'DOCK_LAYOUT=left' "$layout_ov" && grep -qF 'DOCK_LAYOUT=left' "$layout_live" \
    && [[ $(cat "$layout_state/dill-do-ts/overrides/monitor-profiles.conf.base-sha256") == "$(digest_of "$layout_base")" ]]; then
    pass "set-layout stores the choice as an override and publishes it to the live file"
else
    fail "set-layout override wrong (rc=$rc): $(cat "$work/set-layout.log")"
fi
if [[ $(git -C "$ROOT" status --porcelain -- hosts) == "$git_before" ]]; then
    pass "set-layout leaves the repository hosts tree untouched"
else
    fail "set-layout dirtied the repository: $(git -C "$ROOT" status --porcelain -- hosts)"
fi
DILL_DO_TS_DIR="$ROOT" REAL_HOME="$layout_home" XDG_CONFIG_HOME="$layout_cfg" \
    XDG_STATE_HOME="$layout_state" STATE_FILE="$layout_state/dill-do-ts/managed.tsv" \
    BACKUP_DIR="$layout_home/.dill-do-ts-backup/run" HOST_NAME=desktop DRY_RUN=0 \
    install_dock_conf >/dev/null 2>&1
if grep -qF 'DOCK_LAYOUT=left' "$layout_live"; then
    pass "the saved dock choice survives a repeated install pass"
else
    fail "repeated install pass clobbered the dock choice: $(cat "$layout_live" 2>/dev/null)"
fi
# set-layout --dry-run writes nothing.
layout_cfg2="$work/layout-config2"
layout_state2="$work/layout-state2"
mkdir -p "$layout_cfg2"
env HOME="$layout_home" XDG_CONFIG_HOME="$layout_cfg2" XDG_STATE_HOME="$layout_state2" \
    XDG_DATA_HOME="$layout_home/.local/share" XDG_CACHE_HOME="$layout_home/.cache" \
    HOST_NAME=desktop \
    bash "$ROOT/modules/monitor-profiles/.local/bin/dill-do-ts/monitor-profiles.sh" set-layout right --dry-run \
    >"$work/set-layout-dry.log" 2>&1; rc=$?
if ((rc == 0)) && [[ ! -e $layout_state2 && ! -e $layout_cfg2/hypr/monitor-profiles.conf ]] \
    && grep -qF '[dry-run]' "$work/set-layout-dry.log"; then
    pass "set-layout --dry-run creates no override and writes no live file"
else
    fail "set-layout --dry-run wrote state (rc=$rc): $(cat "$work/set-layout-dry.log")"
fi

# --- uninstall behavior ---------------------------------------------------------------
reset_state
live="$XDG_CONFIG_HOME/hypr/monitor-profiles.conf"
base="$DILL_DO_TS_DIR/hosts/desktop/monitor-profiles.conf"
mkdir -p "$(dirname "$live")"
printf 'DOCK_LAYOUT=right\n' >"$live"
base_digest="$(digest_of "$base")"
printf 'copy\t%s\t%s\t%s\t-\n' "$live" "$base" "$base_digest" >"$STATE_FILE"
printf 'DOCK_LAYOUT=left\n' | override_write monitor-profiles.conf >/dev/null
override_publish monitor-profiles.conf "$live" >/dev/null
ASSUME_YES=1 DRY_RUN=0 DO_SYSTEM=0 FORCE=0 uninstall_run "" >"$work/uninstall1.log" 2>&1
if [[ -f $live && $(cat "$live") == 'DOCK_LAYOUT=left' ]] \
    && [[ -f $(override_path monitor-profiles.conf) ]]; then
    pass "uninstall keeps a published file that differs from the install row and preserves the override"
else
    fail "uninstall edited-file case wrong: live=$(cat "$live" 2>/dev/null) ov=$(ls "$(override_dir)" 2>/dev/null)"
fi
# Live matching the install row: uninstall removes it, the override survives
# and a reinstall publishes it again.
reset_state
mkdir -p "$(dirname "$live")"
printf 'DOCK_LAYOUT=left\n' | override_write monitor-profiles.conf >/dev/null
override_publish monitor-profiles.conf "$live" >/dev/null
printf 'copy\t%s\t%s\t%s\t-\n' "$live" "$base" "$(digest_of "$live")" >"$STATE_FILE"
ASSUME_YES=1 DRY_RUN=0 DO_SYSTEM=0 FORCE=0 uninstall_run "" >"$work/uninstall2.log" 2>&1
if [[ ! -e $live && -f $(override_path monitor-profiles.conf) ]]; then
    pass "uninstall removes a live file matching the install row and preserves the override"
else
    fail "uninstall matching-file case wrong: live=$(ls -l "$live" 2>&1) ov=$(ls "$(override_dir)" 2>/dev/null)"
fi
install_dock_conf >/dev/null 2>&1
if [[ -f $live && $(cat "$live") == 'DOCK_LAYOUT=left' ]]; then
    pass "a reinstall republishes the preserved override"
else
    fail "reinstall did not republish the override: $(cat "$live" 2>/dev/null)"
fi

# --- migration rules: uncommitted hosts edit, no overwrite, untracked refused ------
reset_state
base="$DILL_DO_TS_DIR/hosts/desktop/input.lua"
printf 'dirty edit\n' >"$base"
: >"$prompt_log"
PROMPT_ANSWER=no override_migrate_host_file input.lua >/dev/null 2>&1; rc=$?
if ((rc != 0)) && [[ ! -e $(override_path input.lua) && $(cat "$base") == 'dirty edit' ]] && [[ -s $prompt_log ]]; then
    pass "declining migration returns nonzero and leaves the uncommitted hosts file untouched"
else
    fail "declined migration wrong (rc=$rc): ov=$(ls "$(override_path input.lua)" 2>/dev/null) base=$(cat "$base")"
fi
: >"$prompt_log"
PROMPT_ANSWER=yes override_migrate_host_file input.lua >/dev/null 2>&1; rc=$?
ov="$(override_path input.lua)"
if ((rc == 0)) && [[ $(cat "$ov") == 'dirty edit' ]] \
    && git -C "$DILL_DO_TS_DIR" diff --quiet HEAD -- hosts/desktop/input.lua \
    && [[ $(cat "$(override_hash_path input.lua)") == "$(digest_of "$base")" ]]; then
    pass "accepted migration returns zero, seeds the override, restores the repo file and hashes the restored base"
else
    fail "migration wrong (rc=$rc): ov=$(cat "$ov" 2>/dev/null) dirty=$(git -C "$DILL_DO_TS_DIR" status --porcelain -- hosts/desktop/input.lua) hash=$(cat "$(override_hash_path input.lua)" 2>/dev/null) base=$(digest_of "$base")"
fi
printf 'another edit\n' >"$base"
: >"$prompt_log"
PROMPT_ANSWER=yes override_migrate_host_file input.lua >/dev/null 2>&1; rc=$?
if ((rc != 0)) && [[ $(cat "$ov") == 'dirty edit' ]] && [[ $(cat "$base") == 'another edit' ]] && [[ ! -s $prompt_log ]]; then
    pass "an existing override with a dirty base returns nonzero, blocks the checkout and is never overwritten"
else
    fail "existing override guard failed (rc=$rc): ov=$(cat "$ov" 2>/dev/null) base=$(cat "$base") prompts=$(cat "$prompt_log")"
fi
git -C "$DILL_DO_TS_DIR" checkout -q HEAD -- hosts/desktop/input.lua
: >"$prompt_log"
override_migrate_host_file input.lua >/dev/null 2>&1; rc=$?
if ((rc == 0)) && [[ $(cat "$ov") == 'dirty edit' ]] && [[ ! -s $prompt_log ]]; then
    pass "an existing override with a clean base returns zero without prompting"
else
    fail "existing override clean-base guard failed (rc=$rc): ov=$(cat "$ov" 2>/dev/null) prompts=$(cat "$prompt_log")"
fi
rm -f "$(override_path input.lua)" "$(override_hash_path input.lua)"
printf 'no prompt dirty\n' >"$base"
saved_tui_confirm="$(declare -f tui_confirm)"
unset -f tui_confirm
out="$(override_migrate_host_file input.lua 2>&1)"; rc=$?
eval "$saved_tui_confirm"
if ((rc != 0)) && [[ ! -e $(override_path input.lua) ]] \
    && [[ $(cat "$base") == 'no prompt dirty' ]] \
    && [[ $out == *"no confirmation prompt available"* ]]; then
    pass "migration without a confirmation prompt returns nonzero and leaves the dirty base untouched"
else
    fail "missing-prompt migration wrong (rc=$rc): out=$(tail -n1 <<<"$out") base=$(cat "$base") ov=$(ls "$(override_path input.lua)" 2>/dev/null)"
fi
mkdir -p "$(override_dir)"
: >"$prompt_log"
# shellcheck disable=SC2329 # race simulation: the override appears mid-prompt
tui_confirm() {
    printf '%s\n' "$*" >>"$prompt_log"
    printf 'race override\n' >"$(override_path input.lua)"
    return 0
}
out="$(override_migrate_host_file input.lua 2>&1)"; rc=$?
eval "$saved_tui_confirm"
if ((rc != 0)) && [[ $(cat "$(override_path input.lua)") == 'race override' ]] \
    && [[ $(cat "$base") == 'no prompt dirty' ]] \
    && [[ $out == *"gained an override"* ]]; then
    pass "an override appearing mid-prompt returns nonzero and is left untouched"
else
    fail "mid-prompt override race wrong (rc=$rc): out=$(tail -n1 <<<"$out") ov=$(cat "$(override_path input.lua)" 2>/dev/null) base=$(cat "$base")"
fi
rm -f "$(override_path input.lua)" "$(override_hash_path input.lua)"
git -C "$DILL_DO_TS_DIR" checkout -q HEAD -- hosts/desktop/input.lua
printf 'untracked\n' >"$DILL_DO_TS_DIR/hosts/desktop/migrate-me.conf"
out="$(override_migrate_host_file migrate-me.conf 2>&1)"; rc=$?
if ((rc != 0)) && [[ ! -e $(override_path migrate-me.conf) ]] \
    && [[ $(cat "$DILL_DO_TS_DIR/hosts/desktop/migrate-me.conf") == untracked ]]; then
    pass "an untracked file is refused by migration"
else
    fail "untracked migration not refused (rc=$rc): $out"
fi
rm -f "$DILL_DO_TS_DIR/hosts/desktop/migrate-me.conf"
git -C "$DILL_DO_TS_DIR" checkout -q HEAD -- hosts/desktop/input.lua

# --- install --dry-run lists the winning source and creates nothing -------------------
dry="$work/dry"
# shellcheck source=/dev/null
source "$ROOT/tests/fixtures/install-dry-run.sh"
install_dry_run_stubs "$dry"
out="$(install_dry_run_exec "$dry" "$ROOT" "$dry/state" HOST_NAME=desktop 2>&1)"
if [[ $out == *"override source: monitor-profiles.conf <- $ROOT/hosts/desktop/monitor-profiles.conf (repo base)"* ]] \
    && [[ $out == *"override source: input.lua <- $ROOT/hosts/desktop/input.lua (repo base)"* ]] \
    && [[ ! -e $dry/state ]]; then
    pass "install --dry-run lists the winning source per override target and creates no state"
else
    fail "dry-run listing wrong: $(grep 'override source' <<<"$out" | head -4)"
fi
mkdir -p "$dry/state2/dill-do-ts/overrides"
printf 'DOCK_LAYOUT=ask\n' >"$dry/state2/dill-do-ts/overrides/monitor-profiles.conf"
printf '%s\n' "$(digest_of "$ROOT/hosts/desktop/monitor-profiles.conf")" \
    >"$dry/state2/dill-do-ts/overrides/monitor-profiles.conf.base-sha256"
printf 'hl.config({ input = { sensitivity = -0.25 } })\n' \
    >"$dry/state2/dill-do-ts/overrides/input.lua"
out="$(install_dry_run_exec "$dry" "$ROOT" "$dry/state2" HOST_NAME=desktop 2>&1)"
if [[ $out == *"override source: monitor-profiles.conf <- $dry/state2/dill-do-ts/overrides/monitor-profiles.conf"* ]] \
    && [[ $out == *"override source: input.lua <- $dry/state2/dill-do-ts/overrides/input.lua"* ]]; then
    pass "install --dry-run shows the override path as the winning source"
else
    fail "dry-run override listing wrong: $(grep 'monitor-profiles.conf\|input.lua' <<<"$out" | head -3)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
