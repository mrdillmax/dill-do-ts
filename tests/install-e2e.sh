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
# hyprctl reports one synthetic monitor for the monitor-profile render.
cat >"$work/bin/hyprctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/hyprctl.log"
if [[ ${1:-} == monitors ]]; then
    printf '[{"name":"SYNTH-1","width":1920,"height":1080,"refreshRate":60.0,"x":0,"y":0,"scale":1.0}]\n'
fi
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

cat >"$work/run-menu.sh" <<'RUNNER'
#!/usr/bin/env bash
set -uo pipefail
# shellcheck source=/dev/null
source "$WORK/repo/install.sh"
tui_confirm() { printf 'confirm|%s\n' "$*" >>"$FAKE_ROOT/tui.log"; return 0; }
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
        HOST_NAME=desktop GPU_PROFILE=software MODULES_ARG="${RUN_MODULES:-$all_modules}" \
        ASSUME_YES=1 WAYLAND_DISPLAY=wayland-1 \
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

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
((FAIL == 0))
