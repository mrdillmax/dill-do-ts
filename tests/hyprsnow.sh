#!/usr/bin/env bash
# Seasonal hyprsnow control: winter-only startup, generated configs, the
# settings CLI, and the control-center pages.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/modules/hyprsnow/.local/bin/dill-do-ts/snow.sh"
CC="$ROOT/modules/control-center/.local/bin/dill-do-ts/dill-do-ts-control-center"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/home" "$work/state"
export HOME="$work/home"
export XDG_STATE_HOME="$work/state"
export XDG_CONFIG_HOME="$work/home/.config"
export XDG_CACHE_HOME="$work/home/.cache"
STATE="$work/state/dill-do-ts"
STATE_FILE="$STATE/hyprsnow.conf"
CONFIG_LUA="$XDG_CONFIG_HOME/hypr/hyprsnow.lua"
CONFIG_LEGACY="$XDG_CONFIG_HOME/hypr/hyprsnow.conf"
BACKUP_DIR="$STATE/hyprsnow-backup"
MONTH_FILE="$work/month"
LAUNCH_LOG="$work/launched"
PKILL_LOG="$work/pkill"
RUNNING_FILE="$work/running"
export MONTH_FILE LAUNCH_LOG PKILL_LOG RUNNING_FILE

printf '12\n' >"$MONTH_FILE"

# Stubs answer like the real tools: `date +%-m` prints the month; pgrep lists
# a pid only when the fake daemon is running; pkill records its target.
SYS_DATE="$(command -v date)"
cat >"$work/bin/date" <<STUB
#!/bin/sh
case "\${1:-}" in
    +%-m) cat "\$MONTH_FILE" ;;
    *) exec "$SYS_DATE" "\$@" ;;
esac
STUB
cat >"$work/bin/hyprsnow" <<'STUB'
#!/bin/sh
if [ "${1:-}" = "--version" ]; then
    printf 'hyprsnow 1.0.4\n'
    exit 0
fi
printf '%s\n' "$*" >>"$LAUNCH_LOG"
STUB
cat >"$work/bin/pgrep" <<'STUB'
#!/bin/sh
[[ -e $RUNNING_FILE ]] || exit 1
printf '4242\n'
STUB
cat >"$work/bin/pkill" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$PKILL_LOG"
rm -f "$RUNNING_FILE"
STUB
chmod +x "$work/bin"/*
export PATH="$work/bin:/usr/bin:/bin"

wait_for_log() {
    local _
    for _ in {1..60}; do
        [[ -s $LAUNCH_LOG ]] && return 0
        sleep 0.05
    done
    return 1
}

wait_until_file() {   # path
    local _ file="$1"
    for _ in {1..60}; do
        [[ -s $file ]] && return 0
        sleep 0.05
    done
    return 1
}

run() { "$HELPER" "$@"; }

# --- module wiring ------------------------------------------------------------

mod="$ROOT/modules/hyprsnow"
if [[ -x $mod/.local/bin/dill-do-ts/snow.sh ]] && [[ -r $mod/module.conf ]] &&
    grep -qx 'OPTIONAL=1' "$mod/module.conf" &&
    grep -qx 'PACKAGES=(hyprsnow)' "$mod/module.conf"; then
    pass "hyprsnow module ships the helper and the optional marker"
else
    fail "hyprsnow module is incomplete"
fi
if [[ ! -e $mod/.config/hypr/hyprsnow.lua &&
    ! -e $mod/.config/hypr/hyprsnow.conf ]]; then
    pass "the overlay configs are generated, not hand-edited repo files"
else
    fail "shipped repo configs would fight the generated settings"
fi
if awk -F'\t' '$1 == "hyprsnow" && $4 == "no" && $8 == "no" &&
    $7 ~ /install-hyprsnow\.sh/ {found=1} END{exit !found}' \
    "$ROOT/packages/catalog.tsv"; then
    pass "hyprsnow is an opt-in script-installed catalog row (not stale AUR)"
else
    fail "hyprsnow catalog row still points at the AUR package"
fi
if [[ -x $ROOT/scripts/install-hyprsnow.sh ]] &&
    grep -q '^VERSION="1\.0\.4"' "$ROOT/scripts/install-hyprsnow.sh" &&
    grep -q 'EXPECTED_SHA256=' "$ROOT/scripts/install-hyprsnow.sh"; then
    pass "the crates.io installer pins the 1.0.4 crate checksum"
else
    fail "install-hyprsnow.sh is missing its pinned version/checksum"
fi
if command -v luac >/dev/null 2>&1; then
    if luac -p "$mod/.config/hypr/snow.lua" 2>/dev/null; then
        pass "the snow hook compiles"
    else
        fail "snow.lua does not compile"
    fi
else
    pass "luac not installed; Lua compile check skipped"
fi
if grep -q 'dofile, HOME .. "/.config/hypr/snow.lua"' \
    "$ROOT/modules/hypr/.config/hypr/hyprland.lua"; then
    pass "hyprland.lua loads the snow hook"
else
    fail "hyprland.lua does not load snow.lua"
fi
if grep -q 'hl.on("hyprland.start"' "$mod/.config/hypr/snow.lua" &&
    grep -q 'snow.sh autostart' "$mod/.config/hypr/snow.lua"; then
    pass "snow.lua starts the helper at login"
else
    fail "snow.lua does not register the login hook"
fi

# --- seasonal gate and generated configs -------------------------------------

: >"$LAUNCH_LOG"
run autostart
if wait_for_log; then
    pass "autostart in December starts hyprsnow"
else
    fail "hyprsnow did not start in December"
fi
if grep -qx '    intensity = 2,' "$CONFIG_LUA" &&
    grep -qx '    max_opacity = 0.55,' "$CONFIG_LUA" &&
    grep -qx '    color = "#eaf4ff",' "$CONFIG_LUA" &&
    grep -q '^general {' "$CONFIG_LEGACY" &&
    grep -qx '    intensity = 2' "$CONFIG_LEGACY"; then
    pass "autostart writes the subtle Lua defaults and the legacy config"
else
    fail "generated configs are missing expected settings"
fi
if command -v luac >/dev/null 2>&1; then
    if luac -p "$CONFIG_LUA" 2>/dev/null; then
        pass "the generated hyprsnow.lua compiles"
    else
        fail "the generated hyprsnow.lua does not compile"
    fi
else
    pass "luac not installed; generated Lua compile check skipped"
fi

rm -f "$LAUNCH_LOG"
printf '6\n' >"$MONTH_FILE"
run autostart
sleep 0.1
if [[ ! -e $LAUNCH_LOG ]]; then
    pass "autostart in June starts nothing"
else
    fail "hyprsnow started in June: $(cat "$LAUNCH_LOG")"
fi

printf '12\n' >"$MONTH_FILE"
run disable >/dev/null
if [[ $(sed -n 's/^ENABLED=//p' "$STATE_FILE") == 0 ]]; then
    pass "disable stores ENABLED=0"
else
    fail "disable state: $(cat "$STATE_FILE" 2>/dev/null)"
fi
rm -f "$LAUNCH_LOG"
run autostart
sleep 0.1
if [[ ! -e $LAUNCH_LOG ]]; then
    pass "disabled snow does not start in December"
else
    fail "disabled snow still started"
fi

# Enabling outside winter records the choice without launching now.
printf '6\n' >"$MONTH_FILE"
out="$(run enable)"
if [[ $(sed -n 's/^ENABLED=//p' "$STATE_FILE") == 1 &&
    $out == *'starts in months 12,1,2'* && ! -e $LAUNCH_LOG ]]; then
    pass "enable off-season stores the switch and waits for winter"
else
    fail "off-season enable: state=$(cat "$STATE_FILE" 2>/dev/null) out=$out"
fi

# Custom months apply immediately and invalid months are rejected.
out="$(run months 11,12,1,2,3)"
printf '11\n' >"$MONTH_FILE"
rm -f "$LAUNCH_LOG"
run autostart
if [[ $out == *'Snow months: 11,12,1,2,3'* ]] && wait_for_log; then
    pass "custom months let November start snow"
else
    fail "custom months wiring: out=$out log=$(cat "$LAUNCH_LOG" 2>/dev/null)"
fi
if run months 13,0 >/dev/null 2>&1; then
    fail "an invalid month list was accepted"
elif [[ $(run months) == '11,12,1,2,3' ]]; then
    pass "an invalid month list is rejected and the old value kept"
else
    fail "months value changed after rejection: $(run months)"
fi

# Toggle stops a running daemon and starts it again in season.
printf '12\n' >"$MONTH_FILE"
run months 12,1,2 >/dev/null
: >"$RUNNING_FILE"
: >"$PKILL_LOG"
out="$(run toggle)"
if [[ $(sed -n 's/^ENABLED=//p' "$STATE_FILE") == 0 &&
    $out == 'Winter snow disabled' && $(cat "$PKILL_LOG") == '-x hyprsnow' ]]; then
    pass "toggle off stops the running hyprsnow"
else
    fail "toggle off: state=$(cat "$STATE_FILE") out=$out pkill=$(cat "$PKILL_LOG")"
fi
rm -f "$LAUNCH_LOG"
out="$(run toggle)"
if [[ $(sed -n 's/^ENABLED=//p' "$STATE_FILE") == 1 &&
    $out == 'Winter snow enabled' ]] && wait_for_log; then
    pass "toggle on stores ENABLED=1 and starts in season"
else
    fail "toggle on: state=$(cat "$STATE_FILE") out=$out"
fi

: >"$RUNNING_FILE"
out="$(run status)"
if [[ $out == *'running (pid 4242)'* && $out == *'months 12,1,2'* ]]; then
    pass "status reports the daemon and season settings"
else
    fail "status output: $out"
fi
rm -f "$RUNNING_FILE"

# --- settings CLI -------------------------------------------------------------

out="$(run set INTENSITY 7)"
if [[ $out == 'INTENSITY=7' && $(run get INTENSITY) == 7 ]] &&
    grep -qx '    intensity = 7,' "$CONFIG_LUA" &&
    grep -qx '    intensity = 7' "$CONFIG_LEGACY"; then
    pass "set stores a value and regenerates both configs"
else
    fail "set INTENSITY: out=$out state=$(cat "$STATE_FILE")"
fi

if run set INTENSITY 11 >/dev/null 2>&1; then
    fail "an out-of-range intensity was accepted"
elif [[ $(run get INTENSITY) == 7 ]]; then
    pass "an invalid numeric value is rejected and the old value kept"
else
    fail "intensity changed after rejection: $(run get INTENSITY)"
fi
for bad in 'COLOR red' 'LAYER sideways' 'CRYSTALS maybe' 'MONTHS 1-12'; do
    # shellcheck disable=SC2086 # deliberate word split of the key/value pair
    if run set $bad >/dev/null 2>&1; then
        fail "invalid setting accepted: $bad"
    fi
done
pass "invalid color, layer, boolean and months values are rejected"

run set CRYSTALS 0 >/dev/null
run set COLOR '#cfe8ff' >/dev/null
if grep -qx '    crystals = false,' "$CONFIG_LUA" &&
    grep -qx '    color = "#cfe8ff",' "$CONFIG_LUA"; then
    pass "booleans and colors render into hyprsnow.lua"
else
    fail "boolean/color render mismatch: $(cat "$CONFIG_LUA")"
fi

out="$(run preset blizzard)"
if [[ $out == 'Preset: blizzard' && $(run get INTENSITY) == 10 &&
    $(run get WIND) == 220.0 ]] &&
    grep -qx '    wind = 220.0,' "$CONFIG_LUA"; then
    pass "presets apply upstream values to the state and Lua config"
else
    fail "preset blizzard: out=$out intensity=$(run get INTENSITY) wind=$(run get WIND)"
fi
if run preset nope >/dev/null 2>&1; then
    fail "an unknown preset was accepted"
else
    pass "an unknown preset is rejected"
fi

# Hand edits to generated files are backed up before the next rewrite.
printf '%s\n' '-- hand edited marker' >"$CONFIG_LUA"
run set FPS 30 >/dev/null
backup="$(find "$BACKUP_DIR" -name 'hyprsnow.lua.*' -print -quit 2>/dev/null)"
if [[ -n $backup ]] && grep -qx -- '-- hand edited marker' "$backup" &&
    grep -qx '    fps = 30,' "$CONFIG_LUA"; then
    pass "a hand-edited config is backed up before regeneration"
else
    fail "backup of hand-edited config: backup=$backup lua=$(cat "$CONFIG_LUA")"
fi

# A stow symlink must not be written through into the repository checkout.
printf '%s\n' '-- symlink target marker' >"$work/linked.lua"
rm -f "$CONFIG_LUA"
ln -s "$work/linked.lua" "$CONFIG_LUA"
run set FPS 45 >/dev/null
if [[ ! -L $CONFIG_LUA ]] && grep -qx -- '-- symlink target marker' "$work/linked.lua" &&
    grep -qx '    fps = 45,' "$CONFIG_LUA"; then
    pass "a linked config is replaced instead of editing its target"
else
    fail "symlink config was written through"
fi

# render rebuilds both configs from saved state without starting the daemon,
# and HYPRSNOW_NO_BACKUP keeps the installer hook from writing its own backups.
rm -rf "$BACKUP_DIR"
printf '%s\n' '-- stale lua' >"$CONFIG_LUA"
printf '%s\n' '# stale legacy' >"$CONFIG_LEGACY"
: >"$LAUNCH_LOG"
if HYPRSNOW_NO_BACKUP=1 run render >/dev/null 2>&1 &&
    grep -qx '    fps = 45,' "$CONFIG_LUA" &&
    grep -qx '    intensity = 10' "$CONFIG_LEGACY" &&
    [[ ! -e $BACKUP_DIR && ! -s $LAUNCH_LOG ]]; then
    pass "render rebuilds both configs from saved state without backup or launch"
else
    fail "render result: lua=$(grep -m1 'fps =' "$CONFIG_LUA" 2>/dev/null) legacy=$(grep -m1 'intensity =' "$CONFIG_LEGACY" 2>/dev/null) backup=$(find "$BACKUP_DIR" 2>/dev/null | head -3)"
fi

# A stale 0.1.6 binary still starts but warns to run the crates.io installer.
mkdir -p "$work/old-bin"
cat >"$work/old-bin/hyprsnow" <<'STUB'
#!/bin/sh
if [ "${1:-}" = "--version" ]; then
    printf 'hyprsnow 0.1.6\n'
    exit 0
fi
printf 'old %s\n' "$*" >>"$LAUNCH_LOG"
STUB
chmod +x "$work/old-bin/hyprsnow"
rm -f "$LAUNCH_LOG"
out="$(PATH="$work/old-bin:$PATH" run start 2>&1)"
if [[ $out == *'hyprsnow 0.1.6 is outdated'*'scripts/install-hyprsnow.sh'* ]]; then
    pass "an outdated AUR binary warns on start"
else
    fail "no outdated-binary warning: $out"
fi

# The ~/.local/bin build wins even when PATH finds the stale AUR binary first.
mkdir -p "$work/local-home/.local/bin"
cat >"$work/local-home/.local/bin/hyprsnow" <<STUB
#!/bin/sh
if [ "\${1:-}" = "--version" ]; then
    printf 'hyprsnow 1.0.4\\n'
    exit 0
fi
printf 'local %s\\n' "\$*" >>"$work/local-launch"
STUB
chmod +x "$work/local-home/.local/bin/hyprsnow"
rm -f "$work/local-launch"
out="$(
    HOME="$work/local-home" XDG_STATE_HOME="$work/local-state" \
        XDG_CONFIG_HOME="$work/local-config" PATH="$work/old-bin:$PATH" \
        "$HELPER" start 2>&1
)"
if [[ $out == *'Snow started'* && $out != *'outdated'* ]] &&
    wait_until_file "$work/local-launch" &&
    grep -q '^local ' "$work/local-launch"; then
    pass "the local hyprsnow build is preferred over a stale PATH binary"
else
    fail "local binary preference: out=$out log=$(cat "$work/local-launch" 2>/dev/null)"
fi

# Script package detection wants a 1.x binary, not the stale AUR 0.1.6.
# shellcheck source=/dev/null
source "$ROOT/lib/modules.sh"
mkdir -p "$work/ver-new/.local/bin" "$work/ver-old-bin"
printf '#!/bin/sh\necho "hyprsnow 1.0.4"\n' >"$work/ver-new/.local/bin/hyprsnow"
printf '#!/bin/sh\necho "hyprsnow 0.1.6"\n' >"$work/ver-old-bin/hyprsnow"
chmod +x "$work/ver-new/.local/bin/hyprsnow" "$work/ver-old-bin/hyprsnow"
if is_script_package hyprsnow && is_script_package spicetify-cli &&
    REAL_HOME="$work/ver-new" script_package_installed hyprsnow; then
    pass "a local hyprsnow 1.x satisfies the script package check"
else
    fail "hyprsnow 1.x was not recognized as installed"
fi
if ! REAL_HOME="$work/no-home" PATH="$work/ver-old-bin:$PATH" \
    script_package_installed hyprsnow; then
    pass "the stale AUR 0.1.6 binary is not accepted as the module package"
else
    fail "hyprsnow 0.1.6 counted as the current package"
fi

# Missing hyprsnow names the package on an explicit manual start.
mkdir -p "$work/no-bin"
for tool in bash sh awk basename cat chmod cmp cp dirname head install mkdir \
    mktemp mv rm sed; do
    ln -s "$(command -v "$tool")" "$work/no-bin/$tool"
done
for tool in date pgrep pkill; do
    ln -s "$work/bin/$tool" "$work/no-bin/$tool"
done
if out="$(
    STATE_DIR="$work/missing-state" \
        XDG_CONFIG_HOME="$work/missing-config" \
        PATH="$work/no-bin" "$HELPER" start 2>&1
)"; then
    fail "start succeeded without hyprsnow"
elif [[ $out == *'hyprsnow is not installed'* ]]; then
    pass "a missing hyprsnow is reported on manual start"
else
    fail "missing hyprsnow message: $out"
fi

# --- control-center integration ----------------------------------------------

mkdir -p "$work/cc-bin"
cat >"$work/cc-bin/snow.sh" <<STUB
#!/bin/sh
printf '%s\n' "\$*" >>"\$CC_CALLS"
exec "$HELPER" "\$@"
STUB
chmod +x "$work/cc-bin/snow.sh"
export CC_CALLS="$work/cc-calls"

label="$(
    # shellcheck source=/dev/null
    source "$CC"
    feature_label hyprsnow 'winter snow'
)"
if [[ $label == 'Disable winter snow' ]]; then
    pass "feature label offers disabling while snow is on"
else
    fail "feature label on: $label"
fi

note="$(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2030,SC2031 # subshell PATH for the stub helper
    export PATH="$work/cc-bin:$PATH"
    # shellcheck disable=SC2329 # called by snow_toggle
    notify() { printf '%s\n' "$*"; }
    snow_toggle
)"
if [[ $note == 'Winter snow disabled' && $(cat "$work/cc-calls") == toggle ]] &&
    [[ $(sed -n 's/^ENABLED=//p' "$STATE_FILE") == 0 ]]; then
    pass "control-center toggle goes through snow.sh"
else
    fail "control-center toggle: note=$note calls=$(cat "$work/cc-calls" 2>/dev/null)"
fi
: >"$CC_CALLS"

note="$(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2329 # called by snow_toggle
    notify() { printf '%s\n' "$*"; }
    # shellcheck disable=SC2329 # called by snow_toggle
    snow.sh() { printf 'snow: nope\n' >&2; return 1; }
    snow_toggle
)"
if [[ $note == *'snow: nope'* ]]; then
    pass "control-center toggle reports the helper's error"
else
    fail "control-center toggle hid the error: $note"
fi

label="$(
    # shellcheck source=/dev/null
    source "$CC"
    feature_label hyprsnow 'winter snow'
)"
if [[ $label == 'Enable winter snow' ]]; then
    pass "the feature label switches to enable while snow is off"
else
    fail "feature label off: $label"
fi

# snow_set forwards to the helper and surfaces validation errors.
out="$(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2030,SC2031 # subshell PATH for the stub helper
    export PATH="$work/cc-bin:$PATH"
    # shellcheck disable=SC2329 # called by snow_set
    notify() { printf '%s\n' "$*"; }
    snow_set INTENSITY "Intensity" 7
)"
if [[ $out == 'Intensity: 7' && $(sed -n 's/^INTENSITY=//p' "$STATE_FILE") == 7 ]]; then
    pass "control-center snow_set writes through snow.sh"
else
    fail "snow_set: out=$out state=$(cat "$STATE_FILE")"
fi
: >"$CC_CALLS"
out="$(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2030,SC2031 # subshell PATH for the stub helper
    export PATH="$work/cc-bin:$PATH"
    # shellcheck disable=SC2329 # called by snow_set
    notify() { printf '%s\n' "$*"; }
    snow_set INTENSITY "Intensity" 99
)"
if [[ $out == 'Could not set intensity:'*'invalid value for INTENSITY: 99'* &&
    $(sed -n 's/^INTENSITY=//p' "$STATE_FILE") == 7 ]]; then
    pass "control-center snow_set reports validation errors without changing state"
else
    fail "snow_set error: out=$out"
fi

note="$(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2030,SC2031 # subshell PATH for the stub helper
    export PATH="$work/cc-bin:$PATH"
    # shellcheck disable=SC2329 # called by snow_set
    notify() { printf '%s\n' "$*"; }
    # shellcheck disable=SC2329 # called by snow_preset_page
    pick_icon() { printf 'Blizzard\n'; }
    snow_preset_page
)"
if [[ $note == 'Snow preset: Blizzard' && $(sed -n 's/^INTENSITY=//p' "$STATE_FILE") == 10 ]]; then
    pass "control-center snow_preset_page applies a preset through snow.sh"
else
    fail "snow_preset_page: note=$note state=$(cat "$STATE_FILE")"
fi

(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2030,SC2031 # subshell PATH for the stub helper
    export PATH="$work/cc-bin:$PATH"
    # shellcheck disable=SC2329 # called by features_page
    pick_icon() {
        printf '%s\n' "$@" >"$work/cc-rows"
        return 1
    }
    features_page
)
if grep -q '|Enable winter snow' "$work/cc-rows"; then
    pass "the Features page lists the winter snow toggle"
else
    fail "the Features page has no winter snow row: $(cat "$work/cc-rows" 2>/dev/null)"
fi

(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2030,SC2031 # subshell PATH for the stub helper
    export PATH="$work/cc-bin:$PATH"
    # shellcheck disable=SC2329 # called by snow_page
    pick_icon() {
        printf '%s\n' "$@" >"$work/snow-rows"
        return 1
    }
    snow_page
)
if grep -q 'Preset' "$work/snow-rows" &&
    grep -q 'Snow months: 12,1,2' "$work/snow-rows" &&
    grep -q 'Intensity: 10' "$work/snow-rows" &&
    grep -q 'Color: #eaf4ff' "$work/snow-rows" &&
    grep -q 'Layer: overlay' "$work/snow-rows" &&
    grep -q 'More settings…' "$work/snow-rows"; then
    pass "the Winter snow page lists the live settings"
else
    fail "Winter snow page rows: $(cat "$work/snow-rows" 2>/dev/null)"
fi

(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2030,SC2031 # subshell PATH for the stub helper
    export PATH="$work/cc-bin:$PATH"
    # shellcheck disable=SC2329 # called by snow_advanced_page
    pick_icon() {
        printf '%s\n' "$@" >"$work/snow-advanced"
        return 1
    }
    snow_advanced_page
)
if grep -q 'Min flake size: 1.5 px' "$work/snow-advanced" &&
    grep -q 'Crystals: On' "$work/snow-advanced" &&
    grep -q 'Window collision: On' "$work/snow-advanced" &&
    grep -q 'Back' "$work/snow-advanced"; then
    pass "the advanced snow page exposes the remaining upstream keys"
else
    fail "advanced snow page rows: $(cat "$work/snow-advanced" 2>/dev/null)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
