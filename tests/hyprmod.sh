#!/usr/bin/env bash
# HyprMod user overlay wiring (task 212): hyprland.lua must require
# hyprland-gui.lua after the last section behind an existence check, and the
# settings-app rule must float the HyprMod window. The literal require form is
# load-bearing: HyprMod's setup detection and Hyprland's autoreload track it
# (upstream hyprmod/core/setup.py); a wrapped form hides it from detection,
# and HyprMod would then append its own include and rewrite hyprland.lua
# through its stow symlink. The real Hyprland --verify-config proves the hook
# in a temp HOME: green without the overlay, green with a valid fake one, and
# a broken overlay fails — the require must actually load the file. Skips
# where Hyprland is not installed.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR="$ROOT/modules/hypr/.config/hypr/hyprland.lua"
WR="$ROOT/modules/hypr/.config/hypr/window-rules.lua"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# --- hook form and position ---------------------------------------------------

hook="$(grep -n 'require("hyprland-gui")' "$HYPR" | head -1 | cut -d: -f1)"
rules_load="$(grep -n 'load_section("window-rules"' "$HYPR" | head -1 | cut -d: -f1)"
if [[ -n $hook && -n $rules_load ]] && ((hook > rules_load)); then
    pass "the overlay require follows the window-rules section load"
else
    fail "the hyprland-gui require is missing, or it does not follow the window-rules load"
fi

# The require must stay a bare literal call: pcall/dofile hide it from
# HyprMod's detection regexes (upstream hyprmod/core/setup.py).
if grep -qE '^[[:space:]]*require\("hyprland-gui"\)$' "$HYPR"; then
    pass "the overlay require is literal and unwrapped"
else
    fail "the hyprland-gui require is not a bare literal require(...) call"
fi

# The existence guard keeps a missing overlay from erroring: require runs only
# when io.open found the file.
guard="$(grep -n 'io.open' "$HYPR" | head -1 | cut -d: -f1)"
if [[ -n $guard && -n $hook ]] && ((guard < hook)); then
    pass "the overlay require sits behind an io.open existence guard"
else
    fail "no io.open existence guard before the overlay require"
fi

# --- window rule ----------------------------------------------------------------

rule="$(grep -A7 'name = "hyprmod-float"' "$WR")"
if [[ $rule == *'^io\\.github\\.bluemancz\\.hyprmod$'* &&
      $rule == *'float = true'* && $rule == *'center = true'* &&
      $rule == *'size = { 900, 600 }'* ]]; then
    pass "the HyprMod rule floats, centers and sizes its window"
else
    fail "the hyprmod-float rule is missing its class, float, center or size"
fi

# --- real Hyprland verification ---------------------------------------------------

if ! command -v Hyprland >/dev/null 2>&1; then
    pass "Hyprland is not installed; overlay verification skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 0
fi

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/home/.config/hypr"
cp "$ROOT"/modules/hypr/.config/hypr/*.lua "$work/home/.config/hypr/"

# monitors.lua and colors.lua are absent on purpose: hyprland.lua has pcall
# fallbacks for both. Strip Hyprland's ANSI colors so the greps stay readable.
run_verify() {
    (cd "$work" && HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" \
        Hyprland --verify-config 2>&1 |
        sed -r 's/\x1b\[[0-9;]*m//g')
}

overlay="$work/home/.config/hypr/hyprland-gui.lua"

# Without the overlay the guard skips the require.
out="$(run_verify)"
if grep -qF 'config ok' <<<"$out"; then
    pass "verification is green without the overlay"
else
    fail "verification failed without the overlay: $(tail -2 <<<"$out")"
fi

# With a valid overlay the require fires and the config stays green.
printf 'hl.config({ general = { gaps_in = 7 } })\n' >"$overlay"
out="$(run_verify)"
if grep -qF 'config ok' <<<"$out"; then
    pass "verification is green with the overlay present"
else
    fail "verification failed with the overlay present: $(tail -2 <<<"$out")"
fi

# A broken overlay must fail: prove the require really loads the file, so the
# green above cannot pass vacuously.
printf 'hl.config({ general = { gaps_in = }\n' >"$overlay"
out="$(run_verify)"
if grep -qF 'config ok' <<<"$out"; then
    fail "a broken overlay did not fail verification; the require may not load it"
else
    pass "a broken overlay fails verification: the require loads it"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
