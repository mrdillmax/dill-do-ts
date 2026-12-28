#!/usr/bin/env bash
# End-to-end install/restore on a temporary HOME: real menu actions link every
# module (external tools stubbed), two installs and an interrupted install are
# each undone through restore-date, and the whole HOME tree (types, contents,
# modes, link targets) must match the seeded tree exactly.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

if ! command -v stow >/dev/null 2>&1; then
    pass "stow not installed; skipping end-to-end install test"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/repo" "$work/bin" "$work/tmp"

# A private copy of the repo: installers render into HOME and must never write
# into the checkout. Personal data, task files and tests stay out.
cp -a "$ROOT"/. "$work/repo/"
rm -rf "$work/repo/.git" "$work/repo/personal" "$work/repo/.tasks" \
    "$work/repo/.opencode" "$work/repo/tests"

# Reuse the shared headless install fixture for Hyprland/pacman, then extend
# it with the stubs these full-menu and restore scenarios need.
# shellcheck source=/dev/null
source "$ROOT/tests/fixtures/install-dry-run.sh"
install_dry_run_stubs "$work"

# --- external tools ---------------------------------------------------------
# getent must resolve the scenario's temporary HOME, which changes per env.
cat >"$work/bin/getent" <<'STUB'
#!/usr/bin/env bash
printf 'testuser:x:1000:1000:testuser:%s:/usr/bin/bash\n' "$HOME"
STUB
# hyprctl reports one synthetic monitor for the monitor-profile render and
# models the Lua autoreload option for the folder-adoption scenarios.
cat >"$work/bin/hyprctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/hyprctl.log"
case "${1:-}" in
    monitors)
        printf '[{"name":"SYNTH-1","width":1920,"height":1080,"refreshRate":60.0,"x":0,"y":0,"scale":1.0}]\n'
        ;;
    getoption)
        if [[ ${2:-} == misc:disable_autoreload ]]; then
            state="$(cat "$FAKE_ROOT/hypr-autoreload" 2>/dev/null || printf false)"
            printf 'bool: %s\nset: false\n' "$state"
        fi
        ;;
    eval)
        code="${2:-}"
        if [[ $code == *disable_autoreload*true* && ${HYPRCTL_MODE:-ok} == ok ]]; then
            printf 'true\n' >"$FAKE_ROOT/hypr-autoreload"
        elif [[ $code == *disable_autoreload*false* && ${HYPRCTL_MODE:-ok} == ok ]]; then
            printf 'false\n' >"$FAKE_ROOT/hypr-autoreload"
        fi
        printf 'ok\n'
        ;;
esac
exit 0
STUB
cat >"$work/bin/systemctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/systemctl.log"
if [[ ${1:-} == --user && ${2:-} == list-unit-files ]]; then
    printf 'unit.service enabled\n'
fi
exit 0
STUB
cat >"$work/bin/fish" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/fish.log"
if [[ ${INTERRUPT_INSTALL:-0} == 1 ]]; then
    : >"$FAKE_ROOT/interrupted"
    kill -TERM "$PPID"
    exit 143
fi
exit 0
STUB
cat >"$work/bin/matugen" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/matugen.log"
config="" prev=""
for a in "$@"; do
    [[ $prev == --config ]] && config="$a"
    prev="$a"
done
[[ -r $config ]] || exit 0
while IFS= read -r line; do
    [[ $line =~ ^[[:space:]]*output_path[[:space:]]*=[[:space:]]*[\'\"]([^\'\"]+)[\'\"] ]] || continue
    p="${BASH_REMATCH[1]}"
    p="${p/#\~/$HOME}"
    mkdir -p -- "$(dirname -- "$p")"
    printf 'matugen generated\n' >"$p"
done <"$config"
exit 0
STUB
cat >"$work/bin/pgrep" <<'STUB'
#!/usr/bin/env bash
exit 1
STUB
cat >"$work/bin/pkill" <<'STUB'
#!/usr/bin/env bash
exit 1
STUB
cat >"$work/bin/ddcutil" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
cat >"$work/bin/id" <<'STUB'
#!/usr/bin/env bash
if [[ ${1:-} == -nG ]]; then printf 'testuser i2c\n'; exit 0; fi
exec /usr/bin/id "$@"
STUB
cat >"$work/bin/sudo" <<'STUB'
#!/usr/bin/env bash
printf 'sudo %s\n' "$*" >>"$FAKE_ROOT/sudo.log"
exit 0
STUB
for tool in xdg-mime update-desktop-database kbuildsycoca6 snapper; do
    printf '#!/usr/bin/env bash\nexit 0\n' >"$work/bin/$tool"
done
chmod +x "$work/bin/"*

# --- seeded user tree -------------------------------------------------------
seed_home() {
    local h="$1"
    mkdir -p "$h/.config/hypr" "$h/.config/fastfetch" "$h/.config/waybar/extra" \
        "$h/.config/rofi" "$h/.config/rofi-user" "$h/.config/kitty-user" \
        "$h/.config/mozilla/firefox/abc.default-release" "$h/.config/matugen" \
        "$h/.local/share/applications" "$h/.local/share/icons/win11-concept-cursors" \
        "$h/Obsidian/MyVault/.obsidian"
    printf 'user hyprland\n' >"$h/.config/hypr/hyprland.lua"
    chmod 0640 "$h/.config/hypr/hyprland.lua"
    printf 'user hypridle\n' >"$h/.config/hypr/hypridle.conf"
    chmod 0640 "$h/.config/hypr/hypridle.conf"
    printf 'user hyprlock\n' >"$h/.config/hypr/hyprlock.conf"
    chmod 0600 "$h/.config/hypr/hyprlock.conf"
    printf 'user fastfetch\n' >"$h/.config/fastfetch/config.jsonc"
    printf 'waybar user extra\n' >"$h/.config/waybar/extra/notes.txt"
    chmod 0750 "$h/.config/waybar"
    ln -s ../missing-waybar "$h/.config/waybar/style.css"
    printf 'rofi target\n' >"$h/.config/rofi-user/custom.rasi"
    ln -s ../rofi-user/custom.rasi "$h/.config/rofi/config.rasi"
    printf 'user kitty via symlinked dir\n' >"$h/.config/kitty-user/kitty.conf"
    chmod 0600 "$h/.config/kitty-user/kitty.conf"
    ln -s kitty-user "$h/.config/kitty"
    printf 'user matugen config\n' >"$h/.config/matugen/config.toml"
    chmod 0640 "$h/.config/matugen/config.toml"
    printf 'user firefox js\n' >"$h/.config/mozilla/firefox/abc.default-release/user.js"
    printf 'old cursor file\n' >"$h/.local/share/icons/win11-concept-cursors/old.txt"
    printf 'old cursor index\n' >"$h/.local/share/icons/win11-concept-cursors/index.theme"
    chmod 0600 "$h/.local/share/icons/win11-concept-cursors/index.theme"
    chmod 0700 "$h/.local/share/icons/win11-concept-cursors"
}

# User choices and backup-only files for the Task 3 folder-adoption cases.
seed_owned_choices() {
    local env_root="$1" h="$1/home"
    mkdir -p "$h/.config/hypr/hyprmod" "$h/.config/matugen/templates" \
        "$env_root/state/dill-do-ts"
    printf 'user hypr gui\n' >"$h/.config/hypr/hyprland-gui.lua"
    chmod 0640 "$h/.config/hypr/hyprland-gui.lua"
    printf 'projection preset\n' >"$h/.config/hypr/hyprmod/projection_preset"
    printf '#!/bin/sh\necho switch\n' >"$h/.config/hypr/switch_ws.sh"
    chmod 0755 "$h/.config/hypr/switch_ws.sh"
    printf 'user unknown hypr file\n' >"$h/.config/hypr/custom-unknown.txt"
    printf 'steam user template\n' >"$h/.config/matugen/templates/steam.css"
    printf 'CLOCKWALL=1\n' >"$h/.config/matugen/templates/clockwall.env"
    printf 'yazi = true\n' >"$h/.config/matugen/templates/yazi-theme.toml"
    ln -s missing-target "$h/.config/matugen/templates/dead-template.css"
    ln -s missing-config.conf "$h/.config/rofi/config.conf"
    printf 'wallpaper image\n' >"$h/wallpaper-user.jpg"
    printf '%s\n' "$h/wallpaper-user.jpg" >"$h/.config/hypr/wallpaper.path"
    {
        cat "$work/repo/hosts/desktop/monitor-profiles.conf"
        printf '# user dock choice\n'
    } >"$h/.config/hypr/monitor-profiles.conf"
    mkdir -p "$env_root/state/dill-do-ts/overrides"
    cat >"$env_root/state/dill-do-ts/overrides/input.lua" <<'OVERRIDE'
-- User input override for owned-folder install
hl.config({ input = { sensitivity = -0.42 } })
OVERRIDE
    cat >"$env_root/state/dill-do-ts/overrides/monitors.conf.sh" <<'OVERRIDE'
MON_COUNT=1
MON_NAME=("OVERRIDE-OWNED")
MON_MODE=("1920x1080@60")
MON_POSITION=("0x0")
MON_SCALE=("1")
MON_WS_FIRST=(1)
MON_WS_COUNT=(12)
APP_WS_VESKTOP=6
APP_WS_OBSIDIAN=7
OVERRIDE
    printf 'INTENSITY=7\nCOLOR=#abcdef\n' >"$env_root/state/dill-do-ts/hyprsnow.conf"
}

cat >"$work/run-menu.sh" <<'RUNNER'
#!/usr/bin/env bash
set -uo pipefail
# shellcheck source=/dev/null
source "$WORK/repo/install.sh"
tui_confirm() {
    printf 'confirm|%s\n' "$*" >>"$FAKE_ROOT/tui.log"
    if [[ ${DECLINE_BACKUP_ONLY:-0} == 1 && $* == *"including the backup-only files"* ]]; then
        return 1
    fi
    return 0
}
tui_input() {
    printf 'input|%s\n' "$*" >>"$FAKE_ROOT/tui.log"
    printf '%s\n' "${TUI_INPUT_ANSWER:-}"
}
init_setup
override_report
load_cursor_conf
menu_action "${ACTION:-modules}"
RUNNER
chmod +x "$work/run-menu.sh"

run_menu() {
    local env_root="$1"
    env -i \
        PATH="$work/bin:/usr/bin:/bin" \
        HOME="$env_root/home" TMPDIR="$work/tmp" USER=testuser FAKE_ROOT="$env_root" \
        XDG_STATE_HOME="$env_root/state" \
        XDG_CONFIG_HOME="${RUN_XDG_CONFIG_HOME:-$env_root/home/.config}" \
        XDG_CACHE_HOME="$env_root/cache" \
        XDG_DATA_HOME="$env_root/home/.local/share" \
        DILL_DO_TS_BACKUP_DIR="$env_root/backups" \
        HOST_NAME=desktop GPU_PROFILE=software MODULES_ARG="${RUN_MODULES-$all_modules}" \
        ASSUME_YES=1 WAYLAND_DISPLAY=wayland-1 \
        HYPRLAND_INSTANCE_SIGNATURE="${RUN_HYPR_SIG:-}" \
        HYPRCTL_MODE="${HYPRCTL_MODE:-ok}" \
        DECLINE_BACKUP_ONLY="${DECLINE_BACKUP_ONLY:-0}" \
        WORK="$work" ACTION="${ACTION:-modules}" \
        TUI_INPUT_ANSWER="${TUI_INPUT_ANSWER:-}" \
        INTERRUPT_INSTALL="${INTERRUPT_INSTALL:-0}" \
        bash "$work/run-menu.sh" </dev/null
}

tree_snapshot() {
    local root="$1" out="$2" p
    (
        cd "$root" || exit 1
        find . -mindepth 1 -print0 | LC_ALL=C sort -z |
            while IFS= read -r -d '' p; do
                if [[ -L $p ]]; then
                    printf 'L\t%s\t%s\t%s\n' "$(stat -c %a -- "$p")" "$p" "$(readlink -- "$p")"
                elif [[ -d $p ]]; then
                    printf 'D\t%s\t%s\n' "$(stat -c %a -- "$p")" "$p"
                else
                    printf 'F\t%s\t%s\t%s\n' "$(stat -c %a -- "$p")" "$p" "$(sha256sum -- "$p" | cut -d' ' -f1)"
                fi
            done
    ) >"$out"
}

compare_trees() {
    local label="$1" before="$2" after="$3" diff_file="$4"
    if diff -u "$before" "$after" >"$diff_file"; then
        pass "$label: HOME tree identical to the seeded tree"
    else
        fail "$label: HOME tree differs from the seeded tree"
        sed 's/^/  /' "$diff_file"
    fi
}

new_env() {
    local env_root="$1"
    mkdir -p "$env_root/home" "$env_root/state" "$env_root/backups" "$env_root/tmp"
    seed_home "$env_root/home"
}

all_modules="$(find "$work/repo/modules" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | paste -sd,)"
# select_modules skips the hardware-gated modules on this desktop fixture:
# lid needs HOST_NAME=laptop and battery needs /sys/class/power_supply/BAT*.
runnable_modules=()
for mod in ${all_modules//,/ }; do
    case "$mod" in
        lid|battery) continue ;;
    esac
    runnable_modules+=("$mod")
done
all_module_count="${#runnable_modules[@]}"

# --- scenario 1: install twice, restore the first snapshot ------------------
env1="$work/env1"
new_env "$env1"
tree_snapshot "$env1/home" "$env1/before.tree"

run_menu "$env1" >"$env1/install1.log" 2>&1
rc=$?
if ((rc == 0)); then
    pass "first install exits 0"
else
    fail "first install exited $rc"
    tail -20 "$env1/install1.log"
fi
if [[ -s $env1/backups ]] && compgen -G "$env1/backups/*/manifest.tsv" >/dev/null; then
    pass "first install created a snapshot"
else
    fail "first install did not create a snapshot"
fi
missing=()
for mod in "${runnable_modules[@]}"; do
    grep -qF ":: module: $mod" "$env1/install1.log" || missing+=("$mod")
done
if ((${#missing[@]} == 0)); then
    pass "first install ran all $all_module_count runnable modules"
else
    fail "first install skipped modules: ${missing[*]}"
fi
first_date="$(find "$env1/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
cursor_manifest="$env1/backups/$first_date/manifest.tsv"
cursor_existing="$env1/home/.local/share/icons/win11-concept-cursors/index.theme"
if awk -F'\t' -v p="$cursor_existing" '$1 == "moved" && $2 == p { found = 1 } END { exit !found }' \
    "$cursor_manifest" 2>/dev/null &&
    ! awk -F'\t' -v p="$cursor_existing" '$1 == "created" && $2 == p { found = 1 } END { exit !found }' \
        "$cursor_manifest" 2>/dev/null; then
    pass "cursor tree replacement journals existing files as moved, not created"
else
    fail "cursor tree replacement manifest rows for existing theme file are wrong"
fi

single_owners=(.config/fastfetch/config.jsonc .config/hypr/hyprlock.conf \
    .config/hypr/hypridle.conf)
declare -A single_before=()
for path in "${single_owners[@]}"; do
    single_before["$path"]="$(stat -c %a "$env1/home/$path") $(sha256sum "$env1/home/$path" | cut -d' ' -f1)"
done
idle_mtime_before="$(stat -c %Y "$env1/home/.config/hypr/hypridle.conf")"

sleep 1
run_menu "$env1" >"$env1/install2.log" 2>&1
rc=$?
if ((rc == 0)); then
    pass "second install exits 0"
else
    fail "second install exited $rc"
    tail -20 "$env1/install2.log"
fi
changed=()
for path in "${single_owners[@]}"; do
    now="$(stat -c %a "$env1/home/$path") $(sha256sum "$env1/home/$path" | cut -d' ' -f1)"
    [[ $now == "${single_before[$path]}" ]] || changed+=("$path")
done
if ((${#changed[@]} == 0)); then
    pass "second install leaves single-owner contents and modes unchanged"
else
    fail "second install rewrote single-owner files: ${changed[*]}"
fi
if [[ $(stat -c %Y "$env1/home/.config/hypr/hypridle.conf") == "$idle_mtime_before" ]]; then
    pass "second install does not rewrite matching hypridle.conf"
else
    fail "second install rewrote hypridle.conf even though the profile matched"
fi
noisy=()
for path in "${single_owners[@]}"; do
    grep -F "backup: $env1/home/$path " "$env1/install2.log" >/dev/null &&
        noisy+=("$path")
done
if ((${#noisy[@]} == 0)); then
    pass "second install does not back up single-owner files again"
else
    fail "second install still backs up competing-owner files: ${noisy[*]}"
fi
if ! grep -q '^backup:' "$env1/install2.log"; then
    pass "second install reports no backup noise"
else
    fail "second install reported backups: $(grep -m3 '^backup:' "$env1/install2.log" | tr '\n' ';')"
fi
second_date="$(find "$env1/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | tail -n1)"
recorded=()
for path in "${single_owners[@]}"; do
    if [[ -r $env1/backups/$second_date/manifest.tsv ]] &&
        awk -F'\t' -v p="$env1/home/$path" 'NR > 1 && $2 == p { found = 1 } END { exit !found }' \
            "$env1/backups/$second_date/manifest.tsv" ||
        [[ -e $env1/backups/$second_date/$path ]]; then
        recorded+=("$path")
    fi
done
if ((${#recorded[@]} == 0)); then
    pass "second install snapshot records no rows for unchanged single-owner files"
else
    fail "second install snapshot still recorded unchanged files: ${recorded[*]}"
fi
if [[ ! -e $env1/state/dill-do-ts/idle-backup ]]; then
    pass "install did not write a second idle backup outside the snapshot"
else
    fail "install wrote outside the snapshot: $(find "$env1/state/dill-do-ts/idle-backup" | tr '\n' ' ')"
fi

ACTION=restore-date TUI_INPUT_ANSWER="$first_date" run_menu "$env1" \
    >"$env1/restore1.log" 2>&1
rc=$?
if ((rc == 0)); then
    pass "restore of the first snapshot exits 0"
else
    fail "restore of $first_date exited $rc"
    tail -30 "$env1/restore1.log"
fi
tree_snapshot "$env1/home" "$env1/after1.tree"
compare_trees "after restore $first_date" "$env1/before.tree" \
    "$env1/after1.tree" "$env1/after1.diff"

# --- scenario 2: interrupt an install, restore that snapshot ----------------
env2="$work/env2"
new_env "$env2"
tree_snapshot "$env2/home" "$env2/before.tree"

INTERRUPT_INSTALL=1 run_menu "$env2" >"$env2/install.log" 2>&1
rc=$?
if ((rc != 0)); then
    pass "interrupted install stopped with a nonzero status"
else
    fail "interrupted install exited 0"
fi
if [[ -e $env2/interrupted ]]; then
    pass "interrupt stub fired during the install"
else
    fail "interrupt stub did not fire"
fi
int_date="$(find "$env2/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
if [[ -n $int_date && -s $env2/backups/$int_date/manifest.tsv ]]; then
    pass "interrupted install left a journaled snapshot ($int_date)"
else
    fail "interrupted install left no snapshot"
fi
tree_snapshot "$env2/home" "$env2/interrupted.tree"
if diff -q "$env2/before.tree" "$env2/interrupted.tree" >/dev/null; then
    fail "interrupted install changed nothing before the interrupt"
else
    pass "interrupted install left partial changes to undo"
fi

ACTION=restore-date TUI_INPUT_ANSWER="$int_date" run_menu "$env2" \
    >"$env2/restore.log" 2>&1
rc=$?
if ((rc == 0)); then
    pass "restore of the interrupted snapshot exits 0"
else
    fail "restore of $int_date exited $rc"
    tail -30 "$env2/restore.log"
fi
tree_snapshot "$env2/home" "$env2/after.tree"
compare_trees "after restore of interrupted $int_date" "$env2/before.tree" \
    "$env2/after.tree" "$env2/after.diff"

# --- scenario 3: distinct XDG_CONFIG_HOME is journaled and restored ---------
env3="$work/env3"
new_env "$env3"
xdg3="$env3/home/xdg-config"
mkdir -p "$xdg3/hypr"
printf 'user custom xdg hypridle\n' >"$xdg3/hypr/hypridle.conf"
chmod 0600 "$xdg3/hypr/hypridle.conf"
tree_snapshot "$env3/home" "$env3/before.tree"
RUN_MODULES=idle RUN_XDG_CONFIG_HOME="$xdg3" run_menu "$env3" \
    >"$env3/install.log" 2>&1
rc=$?
xdg_date="$(find "$env3/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
if ((rc == 0)) &&
    [[ $(stat -c %a "$xdg3/hypr/hypridle.conf") == 644 ]] &&
    grep -q '^# Generated by idle-tune.sh;' "$xdg3/hypr/hypridle.conf" &&
    awk -F'\t' -v p="$xdg3/hypr/hypridle.conf" \
        '$1 == "moved" && $2 == p { found = 1 } END { exit !found }' \
        "$env3/backups/$xdg_date/manifest.tsv" 2>/dev/null; then
    pass "idle installer journals and writes the distinct XDG_CONFIG_HOME path"
else
    fail "distinct XDG_CONFIG_HOME install: rc=$rc manifest=$(cat "$env3/backups/$xdg_date/manifest.tsv" 2>/dev/null | grep -F "$xdg3/hypr/hypridle.conf" || echo missing)"
fi
ACTION=restore-date TUI_INPUT_ANSWER="$xdg_date" run_menu "$env3" \
    >"$env3/restore.log" 2>&1
rc=$?
tree_snapshot "$env3/home" "$env3/after.tree"
compare_trees "after restore of $xdg_date (distinct XDG_CONFIG_HOME)" \
    "$env3/before.tree" "$env3/after.tree" "$env3/after.diff"

# --- scenario 4: overrides win on install and reinstall ----------------------
env4="$work/env4"
new_env "$env4"
mkdir -p "$env4/state/dill-do-ts/overrides"
cat >"$env4/state/dill-do-ts/overrides/input.lua" <<'OVERRIDE'
-- User input override
hl.config({ input = { sensitivity = -0.42 } })
OVERRIDE
cat >"$env4/state/dill-do-ts/overrides/monitors.conf.sh" <<'OVERRIDE'
MON_COUNT=1
MON_NAME=("OVERRIDE-1")
MON_MODE=("1920x1080@60")
MON_POSITION=("0x0")
MON_SCALE=("1")
MON_WS_FIRST=(1)
MON_WS_COUNT=(12)
APP_WS_VESKTOP=6
APP_WS_OBSIDIAN=7
OVERRIDE
RUN_MODULES=hypr,mouse-sensitivity run_menu "$env4" >"$env4/install1.log" 2>&1
rc=$?
if ((rc == 0)) &&
    cmp -s "$env4/home/.config/hypr/input.lua" "$env4/state/dill-do-ts/overrides/input.lua" &&
    grep -qF 'OVERRIDE-1' "$env4/home/.config/hypr/monitors.conf.sh" &&
    grep -qF 'name = "OVERRIDE-1"' "$env4/home/.config/hypr/monitors.lua"; then
    pass "install renders input.lua and monitors from user overrides"
else
    fail "override install failed (rc=$rc): input=$(head -1 "$env4/home/.config/hypr/input.lua" 2>/dev/null) monitors=$(grep -m1 'name =' "$env4/home/.config/hypr/monitors.lua" 2>/dev/null)"
fi
printf '-- Reinstalled override\nhl.config({ input = { sensitivity = -0.77 } })\n' \
    >"$env4/state/dill-do-ts/overrides/input.lua"
sed 's/OVERRIDE-1/OVERRIDE-2/g' "$env4/state/dill-do-ts/overrides/monitors.conf.sh" \
    >"$env4/state/dill-do-ts/overrides/monitors.conf.sh.new"
mv "$env4/state/dill-do-ts/overrides/monitors.conf.sh.new" \
    "$env4/state/dill-do-ts/overrides/monitors.conf.sh"
RUN_MODULES=hypr,mouse-sensitivity run_menu "$env4" >"$env4/install2.log" 2>&1
rc=$?
if ((rc == 0)) &&
    cmp -s "$env4/home/.config/hypr/input.lua" "$env4/state/dill-do-ts/overrides/input.lua" &&
    grep -qF 'OVERRIDE-2' "$env4/home/.config/hypr/monitors.conf.sh" &&
    grep -qF 'name = "OVERRIDE-2"' "$env4/home/.config/hypr/monitors.lua"; then
    pass "reinstall keeps user overrides winning for input.lua and monitors.conf.sh"
else
    fail "override reinstall failed (rc=$rc): input=$(head -1 "$env4/home/.config/hypr/input.lua" 2>/dev/null) monitors=$(grep -m1 'name =' "$env4/home/.config/hypr/monitors.lua" 2>/dev/null)"
fi


# --- scenario 5: full no-marker install adopts folders, preserves choices ---
env5="$work/env5"
new_env "$env5"
seed_owned_choices "$env5"
tree_snapshot "$env5/home" "$env5/before.tree"

RUN_MODULES='' run_menu "$env5" >"$env5/install1.log" 2>&1
rc=$?
if ((rc == 0)); then
    pass "full no-marker install exits 0"
else
    fail "full no-marker install exited $rc"
    tail -30 "$env5/install1.log"
fi
date5="$(find "$env5/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
manifest5="$env5/backups/$date5/manifest.tsv"
if [[ -r $manifest5 ]] &&
    awk -F'\t' -v p="$env5/home/.config/hypr" \
        '$1 == "moved" && $2 == p && $3 == "dir" { found = 1 } END { exit !found }' \
        "$manifest5"; then
    pass "full install moves the existing hypr folder as a whole into the snapshot"
else
    fail "full install did not journal a moved hypr directory"
fi
if grep -qF "backup-only: $env5/home/.config/hypr/custom-unknown.txt -> $env5/backups/$date5/.config/hypr/custom-unknown.txt" "$env5/install1.log" &&
    grep -qF "backup-only: $env5/home/.config/rofi/config.conf -> $env5/backups/$date5/.config/rofi/config.conf" "$env5/install1.log" &&
    grep -qF "ASSUME_YES: moving $env5/home/.config/hypr" "$env5/install1.log" &&
    grep -qF "backup: $env5/backups/$date5/.config/hypr" "$env5/install1.log"; then
    pass "full install lists backup-only files and prints the backup path under ASSUME_YES"
else
    fail "backup-only listing or ASSUME_YES backup path missing: $(grep -E 'backup-only|ASSUME_YES|adopting repo-owned' "$env5/install1.log" | head -8 | tr '\n' '; ')"
fi
if grep -qF "confirm|Move $env5/home/.config/hypr to backup, including the backup-only files listed above?" "$env5/tui.log"; then
    pass "full install asks before moving a folder with backup-only files"
else
    fail "no confirmation for backup-only folder move: $(cat "$env5/tui.log" 2>/dev/null | head -10)"
fi
marker5="$env5/state/dill-do-ts/owned-folders.tsv"
if [[ -r $marker5 ]] && awk -F'\t' '
    $1 ~ /[.]config.(hypr|waybar|rofi|kitty|matugen)$/ && $2 == "owned" { seen[$1] = 1 }
    END { exit !(length(seen) == 5) }' "$marker5"; then
    pass "first full install marks every repo-owned folder owned"
else
    fail "ownership marker incomplete: $(cat "$marker5" 2>/dev/null)"
fi
if [[ $(stat -c %a "$env5/home/.config/hypr/hyprland-gui.lua" 2>/dev/null) == 640 &&
    $(cat "$env5/home/.config/hypr/hyprland-gui.lua" 2>/dev/null) == 'user hypr gui' &&
    $(cat "$env5/home/.config/hypr/hyprmod/projection_preset" 2>/dev/null) == 'projection preset' &&
    $(stat -c %a "$env5/home/.config/hypr/switch_ws.sh" 2>/dev/null) == 755 &&
    $(cat "$env5/home/.config/matugen/templates/steam.css" 2>/dev/null) == 'steam user template' &&
    $(cat "$env5/home/.config/matugen/templates/yazi-theme.toml" 2>/dev/null) == 'yazi = true' &&
    ! -e $env5/home/.config/hypr/custom-unknown.txt &&
    ! -L $env5/home/.config/rofi/config.conf ]]; then
    pass "copy-back user files keep content/mode and backup-only files leave the live tree"
else
    # shellcheck disable=SC2012 # failure diagnostics only; paths here have no odd names
    fail "copy-back or backup-only result wrong: $(ls -la "$env5/home/.config/hypr" "$env5/home/.config/matugen/templates" 2>/dev/null | tr '\n' '; ')"
fi
if [[ $(cat "$env5/home/.config/hypr/wallpaper.path" 2>/dev/null) == "$env5/home/wallpaper-user.jpg" ]] &&
    grep -qF '# user dock choice' "$env5/home/.config/hypr/monitor-profiles.conf" &&
    cmp -s "$env5/home/.config/hypr/input.lua" "$env5/state/dill-do-ts/overrides/input.lua" &&
    grep -qF 'OVERRIDE-OWNED' "$env5/home/.config/hypr/monitors.conf.sh" &&
    grep -qx '    intensity = 7,' "$env5/home/.config/hypr/hyprsnow.lua" &&
    grep -qx '    color = "#abcdef",' "$env5/home/.config/hypr/hyprsnow.lua" &&
    grep -qF 'matugen generated' "$env5/home/.config/waybar/colors.css"; then
    pass "full adoption preserves wallpaper, dock layout, overrides, snow state and regenerated outputs"
else
    fail "user choice or regenerated output lost after adoption: wp=$(cat "$env5/home/.config/hypr/wallpaper.path" 2>/dev/null) dock=$(grep -c 'user dock choice' "$env5/home/.config/hypr/monitor-profiles.conf" 2>/dev/null) snow=$(grep -m1 'intensity' "$env5/home/.config/hypr/hyprsnow.lua" 2>/dev/null)"
fi

marker5_hash="$(sha256sum "$marker5" | cut -d' ' -f1)"
RUN_MODULES='' run_menu "$env5" >"$env5/install2.log" 2>&1
rc=$?
second5="$(find "$env5/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | tail -n1)"
manifest5b="$env5/backups/$second5/manifest.tsv"
if ((rc == 0)) &&
    [[ $(sha256sum "$marker5" | cut -d' ' -f1) == "$marker5_hash" ]] &&
    [[ $(cat "$env5/home/.config/hypr/wallpaper.path" 2>/dev/null) == "$env5/home/wallpaper-user.jpg" ]] &&
    [[ $(cat "$env5/home/.config/hypr/hyprland-gui.lua" 2>/dev/null) == 'user hypr gui' ]] &&
    grep -qx '    intensity = 7,' "$env5/home/.config/hypr/hyprsnow.lua"; then
    pass "second full install keeps ownership marker and user choices untouched"
else
    fail "second full install changed marker or choices (rc=$rc): $(tail -5 "$env5/install2.log" | tr '\n' '; ')"
fi
if ! awk -F'\t' -v base="$env5/home/.config" '
    $1 == "moved" && ($2 == base "/hypr" || $2 == base "/waybar" || $2 == base "/rofi" ||
        $2 == base "/kitty" || $2 == base "/matugen") { found = 1 }
    END { exit !found }' "$manifest5b" 2>/dev/null &&
    ! grep -qF "backup: $env5/home/.config/hypr ->" "$env5/install2.log" &&
    ! grep -qF "backup: $env5/home/.config/hypr/monitor-profiles.conf" "$env5/install2.log" &&
    ! grep -qF "backup-only:" "$env5/install2.log" &&
    ! grep -qF "backup: $env5/state/dill-do-ts/owned-folders.tsv" "$env5/install2.log"; then
    pass "second full install does not move own folders or touch the marker"
else
    fail "second full install moved folders or touched marker: $(grep -E 'moved.*\.config/(hypr|waybar|rofi|kitty|matugen)|backup-only|owned-folders' "$manifest5b" "$env5/install2.log" 2>/dev/null | head -5 | tr '\n' '; ')"
fi

RUN_MODULES=waybar run_menu "$env5" >"$env5/partial.log" 2>&1
rc=$?
partial5="$(find "$env5/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | tail -n1)"
manifest5c="$env5/backups/$partial5/manifest.tsv"
if ((rc == 0)) &&
    [[ $(sha256sum "$marker5" | cut -d' ' -f1) == "$marker5_hash" ]] &&
    [[ $(cat "$env5/home/.config/hypr/hyprland-gui.lua" 2>/dev/null) == 'user hypr gui' ]] &&
    [[ -L $env5/home/.config/hypr/hyprland.lua ]] &&
    ! awk -F'\t' -v p="$env5/home/.config/waybar" \
        '$1 == "moved" && $2 == p && $3 == "dir" { found = 1 } END { exit !found }' \
        "$manifest5c" 2>/dev/null; then
    pass "partial reinstall of waybar does not move a folder or drop other modules' files"
else
    fail "partial reinstall changed folders/marker (rc=$rc): $(grep -E 'moved.*\.config/(hypr|waybar)|owned-folders' "$manifest5c" "$env5/partial.log" 2>/dev/null | head -5 | tr '\n' '; ')"
fi

ACTION=restore-date TUI_INPUT_ANSWER="$date5" run_menu "$env5" \
    >"$env5/restore.log" 2>&1
rc=$?
tree_snapshot "$env5/home" "$env5/after.tree"
if ((rc == 0)); then
    pass "restore of adopted full install exits 0"
else
    fail "restore of $date5 exited $rc"
    tail -30 "$env5/restore.log"
fi
compare_trees "after restore of adopted $date5" "$env5/before.tree" \
    "$env5/after.tree" "$env5/after.diff"
if [[ ! -e $marker5 ]]; then
    pass "restoring the adoption snapshot removes the ownership marker"
else
    fail "ownership marker survived restore: $(cat "$marker5")"
fi

# --- scenario 6: partial first install never adopts a folder ----------------
env6="$work/env6"
new_env "$env6"
printf 'keep rofi user file\n' >"$env6/home/.config/rofi/keep-me.txt"
RUN_MODULES=waybar run_menu "$env6" >"$env6/install.log" 2>&1
rc=$?
date6="$(find "$env6/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
if ((rc == 0)) &&
    [[ ! -e $env6/state/dill-do-ts/owned-folders.tsv ]] &&
    [[ $(cat "$env6/home/.config/rofi/keep-me.txt" 2>/dev/null) == 'keep rofi user file' ]] &&
    [[ $(cat "$env6/home/.config/hypr/hyprland.lua" 2>/dev/null) == 'user hyprland' ]] &&
    [[ $(cat "$env6/home/.config/waybar/extra/notes.txt" 2>/dev/null) == 'waybar user extra' ]] &&
    ! awk -F'\t' -v p="$env6/home/.config/waybar" \
        '$1 == "moved" && $2 == p && $3 == "dir" { found = 1 } END { exit !found }' \
        "$env6/backups/$date6/manifest.tsv" 2>/dev/null; then
    pass "partial install without a marker never moves a folder or wipes other modules"
else
    fail "partial unmarked install adopted or dropped files (rc=$rc): $(cat "$env6/install.log" | grep -E 'folder|backup' | head -8 | tr '\n' '; ')"
fi

# --- scenario 7: verified Hyprland autoreload disable and restore -----------
env7="$work/env7"
new_env "$env7"
RUN_MODULES='' RUN_HYPR_SIG=test HYPRCTL_MODE=ok run_menu "$env7" \
    >"$env7/install.log" 2>&1
rc=$?
marker7="$env7/state/dill-do-ts/owned-folders.tsv"
if ((rc == 0)) &&
    grep -qF 'eval hl.config({ misc = { disable_autoreload = true } })' "$env7/hyprctl.log" &&
    grep -qF 'eval hl.config({ misc = { disable_autoreload = false } })' "$env7/hyprctl.log" &&
    [[ $(cat "$env7/hypr-autoreload" 2>/dev/null) == false ]] &&
    awk -F'\t' -v p="$env7/home/.config/hypr" \
        '$1 == p && $2 == "owned" && $3 != "-" { found = 1 } END { exit !found }' \
        "$marker7" 2>/dev/null; then
    pass "Hyprland autoreload is disabled, verified, and restored around folder adoption"
else
    fail "autoreload success path failed (rc=$rc): $(grep -E 'autoreload|hypr' "$env7/hyprctl.log" "$env7/install.log" 2>/dev/null | head -8 | tr '\n' '; ')"
fi

# --- scenario 8: unverified autoreload falls back to file-by-file -----------
env8="$work/env8"
new_env "$env8"
printf 'keep unknown hypr\n' >"$env8/home/.config/hypr/keep-unknown.txt"
RUN_MODULES='' RUN_HYPR_SIG=test HYPRCTL_MODE=broken run_menu "$env8" \
    >"$env8/install.log" 2>&1
rc=$?
date8="$(find "$env8/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
marker8="$env8/state/dill-do-ts/owned-folders.tsv"
if ((rc == 0)) &&
    grep -qF "folder not cleaned: $env8/home/.config/hypr (Hyprland autoreload could not be disabled and verified; installing file-by-file)" "$env8/install.log" &&
    [[ $(cat "$env8/home/.config/hypr/keep-unknown.txt" 2>/dev/null) == 'keep unknown hypr' ]] &&
    [[ -L $env8/home/.config/hypr/hyprland.lua ]] &&
    ! awk -F'\t' -v p="$env8/home/.config/hypr" \
        '$1 == p { found = 1 } END { exit !found }' "$marker8" 2>/dev/null &&
    ! awk -F'\t' -v p="$env8/home/.config/hypr" \
        '$1 == "moved" && $2 == p && $3 == "dir" { found = 1 } END { exit !found }' \
        "$env8/backups/$date8/manifest.tsv" 2>/dev/null &&
    ! grep -qF 'disable_autoreload = false' "$env8/hyprctl.log"; then
    pass "unverified autoreload falls back to file-by-file without moving the hypr folder"
else
    fail "autoreload fallback failed (rc=$rc): $(grep -E 'folder not cleaned|autoreload|keep-unknown' "$env8/install.log" "$env8/hyprctl.log" 2>/dev/null | head -8 | tr '\n' '; ')"
fi

# --- scenario 9: declining the backup-only move keeps the folder ------------
env9="$work/env9"
new_env "$env9"
printf 'keep unknown rofi\n' >"$env9/home/.config/rofi/keep-unknown.txt"
RUN_MODULES='' DECLINE_BACKUP_ONLY=1 run_menu "$env9" >"$env9/install.log" 2>&1
rc=$?
date9="$(find "$env9/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
marker9="$env9/state/dill-do-ts/owned-folders.tsv"
if ((rc == 0)) &&
    grep -qF "backup-only: $env9/home/.config/rofi/keep-unknown.txt" "$env9/install.log" &&
    grep -qF "folder not cleaned: $env9/home/.config/rofi (backup-only move declined)" "$env9/install.log" &&
    [[ $(cat "$env9/home/.config/rofi/keep-unknown.txt" 2>/dev/null) == 'keep unknown rofi' ]] &&
    ! awk -F'\t' -v p="$env9/home/.config/rofi" '$1 == p { found = 1 } END { exit !found }' "$marker9" 2>/dev/null &&
    ! awk -F'\t' -v p="$env9/home/.config/rofi" \
        '$1 == "moved" && $2 == p && $3 == "dir" { found = 1 } END { exit !found }' \
        "$env9/backups/$date9/manifest.tsv" 2>/dev/null; then
    pass "declining the backup-only move keeps the folder and records no ownership"
else
    fail "backup-only decline failed (rc=$rc): $(grep -E 'backup-only|folder not cleaned' "$env9/install.log" 2>/dev/null | head -6 | tr '\n' '; ')"
fi

# --- scenario 10: interrupted adoption resumes without moving again ---------
env10="$work/env10"
new_env "$env10"
seed_owned_choices "$env10"
INTERRUPT_INSTALL=1 RUN_MODULES='' run_menu "$env10" >"$env10/install1.log" 2>&1
rc=$?
marker10="$env10/state/dill-do-ts/owned-folders.tsv"
if ((rc != 0)) &&
    awk -F'\t' '$1 ~ /[.]config.hypr$/ && $2 == "adopting" { found = 1 } END { exit !found }' \
        "$marker10" 2>/dev/null; then
    pass "interrupted full install leaves the hypr folder marker adopting"
else
    fail "interrupted full install left no adopting marker (rc=$rc): $(cat "$marker10" 2>/dev/null | head -6)"
fi
first10="$(find "$env10/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | head -n1)"
RUN_MODULES='' run_menu "$env10" >"$env10/install2.log" 2>&1
rc=$?
second10="$(find "$env10/backups" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | LC_ALL=C sort | tail -n1)"
if ((rc == 0)) &&
    grep -qF "resuming interrupted folder adoption: $env10/home/.config/hypr (backup: $env10/backups/$first10/.config/hypr)" "$env10/install2.log" &&
    awk -F'\t' -v p="$env10/home/.config/hypr" \
        '$1 == p && $2 == "owned" && $3 ~ /[.]config.hypr$/ { found = 1 } END { exit !found }' \
        "$marker10" 2>/dev/null &&
    [[ $(cat "$env10/home/.config/hypr/hyprland-gui.lua" 2>/dev/null) == 'user hypr gui' ]] &&
    [[ $(cat "$env10/home/.config/matugen/templates/steam.css" 2>/dev/null) == 'steam user template' ]] &&
    ! awk -F'\t' -v p="$env10/home/.config/hypr" \
        '$1 == "moved" && $2 == p && $3 == "dir" { found = 1 } END { exit !found }' \
        "$env10/backups/$second10/manifest.tsv" 2>/dev/null; then
    pass "resumed adoption uses the original backup and does not move the folder again"
else
    fail "resumed adoption failed (rc=$rc): $(grep -E 'resuming|adopting|owned-folders' "$env10/install2.log" 2>/dev/null | head -8 | tr '\n' '; ')"
fi

# --- scenario 11: full install missing an owner reports the skipped folder --
owner_home="$work/owner-missing"
mkdir -p "$owner_home/home/.config/hypr"
printf 'keep missing-owner\n' >"$owner_home/home/.config/hypr/keep.txt"
cat >"$work/run-owner-missing.sh" <<'RUNNER'
#!/usr/bin/env bash
set -uo pipefail
source "$WORK/repo/install.sh"
REAL_HOME="$OWNER_HOME/home"
STATE_DIR="$OWNER_HOME/state/dill-do-ts"
BACKUP_DIR="$OWNER_HOME/backups"
LOG_FILE=""
DRY_RUN=0 ASSUME_YES=0 HOST_NAME=desktop GPU_PROFILE=software
MODULES=(waybar)
MODULES_ARG=""
owned_adopt_folder hypr
printf '\nrc=%s\n' "$?"
printf 'desktop-lid=%s\n' "$(HOST_NAME=desktop owned_folder_owners hypr | grep -cx lid || true)"
printf 'laptop-lid=%s\n' "$(HOST_NAME=laptop owned_folder_owners hypr | grep -cx lid || true)"
RUNNER
chmod +x "$work/run-owner-missing.sh"
env -i PATH="$work/bin:/usr/bin:/bin" HOME="$owner_home/home" \
    TMPDIR="$work/tmp" USER=testuser FAKE_ROOT="$owner_home" \
    WORK="$work" OWNER_HOME="$owner_home" \
    bash "$work/run-owner-missing.sh" >"$owner_home/out.log" 2>&1
if grep -qF "folder not cleaned: $owner_home/home/.config/hypr (owners not selected:" "$owner_home/out.log" &&
    grep -qF 'control-center' "$owner_home/out.log" &&
    grep -qF 'desktop-lid=0' "$owner_home/out.log" &&
    grep -qF 'laptop-lid=1' "$owner_home/out.log" &&
    [[ $(cat "$owner_home/home/.config/hypr/keep.txt" 2>/dev/null) == 'keep missing-owner' ]] &&
    [[ ! -e $owner_home/state/dill-do-ts/owned-folders.tsv ]]; then
    pass "full install with a missing owner says the folder was not cleaned and why"
else
    fail "missing-owner report wrong: $(cat "$owner_home/out.log" | tr '\n' '; ')"
fi

# --- scenario 12: duplicate marker rows from the old key bug use the latest --
dup_home="$work/dup-marker"
mkdir -p "$dup_home/home/.config/hypr" "$dup_home/state/dill-do-ts"
printf 'keep duplicate marker\n' >"$dup_home/home/.config/hypr/keep.txt"
cat >"$dup_home/state/dill-do-ts/owned-folders.tsv" <<EOF
$dup_home/home/.config/hypr	adopting	$dup_home/missing-old-backup
$dup_home/home/.config/hypr	owned	$dup_home/backups/.config/hypr
EOF
cat >"$work/run-dup-marker.sh" <<'RUNNER'
#!/usr/bin/env bash
set -uo pipefail
source "$WORK/repo/install.sh"
REAL_HOME="$DUP_HOME/home"
STATE_DIR="$DUP_HOME/state/dill-do-ts"
DRY_RUN=1
printf 'state=%s\n' "$(owned_marker_state hypr)"
printf 'backup=%s\n' "$(owned_marker_backup hypr)"
RUNNER
chmod +x "$work/run-dup-marker.sh"
env -i PATH="$work/bin:/usr/bin:/bin" HOME="$dup_home/home" \
    TMPDIR="$work/tmp" USER=testuser FAKE_ROOT="$dup_home" \
    WORK="$work" DUP_HOME="$dup_home" \
    bash "$work/run-dup-marker.sh" >"$dup_home/out.log" 2>&1
if grep -qx 'state=owned' "$dup_home/out.log" &&
    grep -qx "backup=$dup_home/backups/.config/hypr" "$dup_home/out.log"; then
    pass "duplicate marker rows resolve to the newest row"
else
    fail "duplicate marker resolution wrong: $(cat "$dup_home/out.log" | tr '\n' '; ')"
fi

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
((FAIL == 0))
