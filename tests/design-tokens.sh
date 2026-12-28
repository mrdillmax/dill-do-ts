#!/usr/bin/env bash
# Design token checker: fixture verdicts for every forbidden value of
# DESIGN.md section 10, a green repo scan under the exempt list, and the
# matugen roles DESIGN.md section 3 depends on.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECKER="$ROOT/scripts/check-design.sh"
PASS=0
FAIL=0

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# expect_violation NAME CONTENT KEYWORD: the checker must fail the fixture
# with a FAIL line carrying KEYWORD.
expect_violation() {
    local name="$1" content="$2" keyword="$3" out rc
    printf '%s\n' "$content" >"$work/$name"
    out="$(bash "$CHECKER" "$work/$name" 2>&1)"
    rc=$?
    if ((rc != 0)) && grep -q 'FAIL' <<< "$out" && grep -q -- "$keyword" <<< "$out"; then
        pass "$name flagged ($keyword)"
    else
        fail "$name not flagged for $keyword (rc=$rc): $out"
    fi
}

# expect_clean NAME CONTENT: the checker must accept the fixture.
expect_clean() {
    local name="$1" content="$2" out rc
    printf '%s\n' "$content" >"$work/$name"
    out="$(bash "$CHECKER" "$work/$name" 2>&1)"
    rc=$?
    if ((rc == 0)) && ! grep -q 'FAIL' <<< "$out"; then
        pass "$name accepted"
    else
        fail "$name rejected (rc=$rc): $out"
    fi
}

# --- clean fixture stays green ------------------------------------------------
clean='/* Clean fixture: DESIGN.md sections 4-6 conform. */
#tray {
  background-color: @surface_container;
  font-weight: 500;
  padding: 4px 8px;
  border-radius: 12px;
  transition: background-color 150ms cubic-bezier(0.2, 0, 0, 1);
}
#reset {
  box-shadow: none;
  border-radius: 8px 8px 0 0;
}'
printf '%s\n' "$clean" >"$work/clean.css"
out="$(bash "$CHECKER" "$work/clean.css" 2>&1)"
rc=$?
if ((rc == 0)) && ! grep -q 'FAIL' <<< "$out"; then
    pass "clean fixture accepted"
else
    fail "clean fixture rejected (rc=$rc): $out"
fi

# --- one fixture per forbidden rule ------------------------------------------
expect_violation hex.css '#a { color: #ff0000; }' "colour literal"
expect_violation rgb.css '#a { color: rgb(1, 2, 3); }' "colour literal"
expect_violation weight.css '#a { font-weight: 800; }' "font weight"
expect_violation bold.css '#a { font-weight: bold; }' "font weight"
expect_violation motion.css '#a { transition: 0.5s ease-out; }' "exceeds 200ms"
expect_violation motion-ms.css '#a { transition: background-color 300ms; }' "exceeds 200ms"
expect_violation trans-all.css '#a { transition: all 0.15s; }' "transition: all"
expect_violation spacing.css '#a {
  padding: 13px;
}' "off scale"
expect_violation six.css '#a {
  padding: 6px;
}' "off scale"
expect_violation radius.css '#a { border-radius: 10px; }' "radius"
expect_violation shadow.css '#a { box-shadow: 0 2px 4px black; }' "box-shadow is forbidden"
expect_violation shadow-inset.css '#a { box-shadow: inset 0 -2px red; }' "box-shadow is forbidden"
expect_violation gradient.css '#a { background: linear-gradient(red, blue); }' "linear-gradient"
expect_violation weight-750.css '#a { font-weight: 750; }' "font weight"
expect_violation rem-spacing.css '#a {
  padding: 1rem;
}' "not px"
expect_violation percent-radius.css '#a { border-radius: 50%; }' "not px"

# --- duration forms: leading dot is legal CSS time (.15s = 150ms) -------------
expect_clean dot-seconds.css '#a {
  transition: background-color .15s cubic-bezier(0.2, 0, 0, 1);
}'
expect_violation long-seconds.css '#a {
  transition: background-color 1.5s;
}' "exceeds 200ms"

# --- non-CSS templates: format-neutral rules only ------------------------------
expect_violation template-hex.conf 'frame_color = #ff0000' "colour literal"
expect_clean template-spacing.conf '# dmenu-style ini: spacing rules are manual here
frame =
  padding = 13px'

# --- discovery: a new style file lands scanned without touching the script ----
disco="$work/disco"
mkdir -p "$disco/modules/demo/.config/demo"
printf '#a { color: #ff0000; }\n' >"$disco/modules/demo/.config/demo/style.css"
# Mirror the non-CSS template paths so the only failure is the discovered file:
# a stale-exempt line here would mask the assertion's specificity.
mkdir -p "$disco/modules/matugen/.config/matugen/templates"
touch "$disco/modules/matugen/.config/matugen/templates/dunstrc" \
    "$disco/modules/matugen/.config/matugen/templates/hyprlock.conf" \
    "$disco/modules/matugen/.config/matugen/templates/kitty.conf"
out="$(DESIGN_ROOT="$disco" bash "$CHECKER" 2>&1)"
rc=$?
if ((rc != 0)) && grep -q 'style.css' <<< "$out" && ! grep -q 'stale exempt' <<< "$out"; then
    pass "discovery scans a new modules/ style file"
else
    fail "discovery missed the new style file (rc=$rc): $out"
fi

# --- stale exempt entries fail loudly ------------------------------------------
empty="$work/empty"
mkdir -p "$empty/modules"
out="$(DESIGN_ROOT="$empty" bash "$CHECKER" 2>&1)"
rc=$?
if ((rc != 0)) && grep -q 'stale exempt' <<< "$out"; then
    pass "stale exempt entries fail the scan"
else
    fail "stale exempt entries did not fail (rc=$rc): $out"
fi

# --- the repo scan is green under the exempt list ------------------------------
out="$(bash "$CHECKER" 2>&1)"
rc=$?
if ((rc == 0)) && ! grep -q 'FAIL' <<< "$out"; then
    pass "repo scan green (exempt list current)"
else
    fail "repo scan not green (rc=$rc): $out"
fi

# --- matugen roles DESIGN.md section 3 depends on ------------------------------
rofi_tpl="$ROOT/modules/matugen/.config/matugen/templates/rofi.rasi"
waybar_tpl="$ROOT/modules/matugen/.config/matugen/templates/waybar.css"
for role in surface-container-high surface-container-highest outline-variant; do
    if grep -q -- "$role:" "$rofi_tpl"; then
        pass "rofi template defines $role"
    else
        fail "rofi template lacks $role"
    fi
done
if grep -q '{{name}}' "$waybar_tpl"; then
    pass "waybar template loops every matugen role ({{name}})"
else
    fail "waybar template does not loop all roles"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
