#!/usr/bin/env bash
# `binds-cheatsheet.sh` plain, rofi, broken and free-keys modes: list the
# Lua bind files, resolve variables, flag missing commands and show free keys.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT/modules/binds-cheatsheet/.local/bin/dill-do-ts/binds-cheatsheet.sh"
HYPR_SOURCE="$ROOT/modules/hypr/.config/hypr/hyprland.lua"
BINDS_SOURCE="$ROOT/modules/hypr/.config/hypr/binds.lua"
WORKSPACES_SOURCE="$ROOT/modules/hypr/.config/hypr/workspaces.lua"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/.config/hypr" "$work/.local/bin/dill-do-ts" "$work/bin"
cp "$HYPR_SOURCE" "$work/.config/hypr/hyprland.lua"
cp "$BINDS_SOURCE" "$work/.config/hypr/binds.lua"
cp "$WORKSPACES_SOURCE" "$work/.config/hypr/workspaces.lua"
HOME="$work"
export HOME

# Stub the commands the repo binds reference so broken mode treats the shipped
# config as healthy.
for cmd in kitty dolphin rofi qalculate-gtk hyprpicker grimblast hyprctl \
           theme-menu.sh binds-cheatsheet.sh gamemode.sh idle-tune.sh \
           monitor-profiles.sh autostart.sh lock-screen.sh clipboard-menu.sh \
           secondary-clipboard.sh; do
    printf '#!/bin/sh\nexit 0\n' >"$work/bin/$cmd"
    chmod +x "$work/bin/$cmd"
done
for cmd in powermenu.sh dunst-history.sh; do
    printf '#!/bin/sh\nexit 0\n' >"$work/.local/bin/dill-do-ts/$cmd"
    chmod +x "$work/.local/bin/dill-do-ts/$cmd"
done
PATH="$work/bin:/usr/bin:/bin"

# The bind section file and optional module files next to the main config are
# part of the cheatsheet.
printf 'hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("swayosd-client --output-volume raise"))\n' \
    >"$work/.config/hypr/osd.lua"
plain="$("$SCRIPT")"
if [[ $plain == *XF86AudioRaiseVolume* ]]; then
    pass "binds from optional module files are listed"
else
    fail "optional module binds are missing from the cheatsheet"
fi

# binds.lua carries no local command values: they resolve through the VAR
# section hyprland.lua still owns.
if [[ $plain == *'SUPER + C'*'exec: qalculate-gtk'* ]]; then
    pass "binds.lua command vars resolve through the main config"
else
    fail "binds.lua command vars did not resolve"
fi

# The workspace loop binds live in workspaces.lua; the cheatsheet must find
# them there.
if [[ $plain == *'SUPER + <dynamic>'* ]]; then
    pass "workspace loop binds in workspaces.lua are listed"
else
    fail "workspaces.lua workspace binds are missing from the cheatsheet"
fi

# The zoom helper bind is a Lua function, not a dispatcher; it still needs a
# readable action instead of the "dynamic workspace bind" fallback.
if [[ $plain == *'SUPER + SHIFT + Z'*'cursor zoom'* ]]; then
    pass "zoom toggle is labelled as cursor zoom"
else
    fail "zoom toggle action is missing or unreadable"
fi
if [[ $plain == *'SUPER + SHIFT + mouse_up'*'cursor zoom in'* ]]; then
    pass "zoom in is labelled as cursor zoom in"
else
    fail "zoom in action is missing or unreadable"
fi
if [[ $plain == *'SUPER + SHIFT + mouse_down'*'cursor zoom out'* ]]; then
    pass "zoom out is labelled as cursor zoom out"
else
    fail "zoom out action is missing or unreadable"
fi

# The cheatsheet renders the keyboard resize/move binds as friendly text:
# resize with pixel deltas, move by direction.
cfg_render="$work/render.lua"
mkdir -p "$work/renderhome/.config/hypr"
printf 'local mainMod = "SUPER"\n' >"$cfg_render"
printf 'hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.resize({ x = -50, y = 0, relative = true }), { repeating = true })\n' >>"$cfg_render"
printf 'hl.bind(mainMod .. " + ALT + up", hl.dsp.window.move({ direction = "up" }))\n' >>"$cfg_render"
cp "$cfg_render" "$work/renderhome/.config/hypr/hyprland.lua"
render_out="$(HOME="$work/renderhome" "$SCRIPT")"
if grep -q '^SUPER + SHIFT + left.*resize window$' <<<"$render_out"; then
    pass "plain renders resize with arguments"
else
    fail "plain did not render the resize bind: $(grep 'SHIFT + left' <<<"$render_out")"
fi
if grep -q '^SUPER + ALT + up.*move window up$' <<<"$render_out"; then
    pass "plain renders move by direction"
else
    fail "plain did not render the move bind: $(grep 'ALT + up' <<<"$render_out")"
fi

# --- broken mode -------------------------------------------------------------

work2="$(mktemp -d)"
trap 'rm -rf "$work" "$work2"' EXIT
mkdir -p "$work2/.config/hypr"
cfg2="$work2/.config/hypr/hyprland.lua"
cat >"$cfg2" <<'EOF'
local mainMod = "SUPER"
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("true"))
hl.bind(mainMod .. " + SHIFT + X", hl.dsp.exec_cmd("no-such-cmd-xyz"))
hl.bind(mainMod .. " + a", hl.dsp.exec_cmd("true"))
hl.bind(mainMod .. " + Q", hl.dsp.exec_cmd("qutebrowser"))
hl.bind(mainMod .. " + F1", hl.dsp.focus({workspace = 1}))
EOF

# broken: missing command is reported, exit 1
if HOME="$work2" "$SCRIPT" broken >"$work2/broken" 2>&1; then
    fail "broken accepted a missing command"
else
    if grep -q 'no-such-cmd-xyz not found' "$work2/broken"; then
        pass "broken reports the missing command"
    else
        fail "broken output lacks the missing command: $(cat "$work2/broken")"
    fi
fi

# broken: healthy config passes with a message
mkdir -p "$work2/ok/.config/hypr"
printf 'hl.bind("SUPER + T", hl.dsp.exec_cmd("true"))\n' \
    >"$work2/ok/.config/hypr/hyprland.lua"
if out="$(HOME="$work2/ok" "$SCRIPT" broken 2>&1)"; then
    if [[ $out == 'No broken keybinds.' ]]; then
        pass "broken passes a healthy config"
    else
        fail "broken healthy output: $out"
    fi
else
    fail "broken rejected a healthy config"
fi

# plain output carries the warning marker
if [[ $(HOME="$work2" "$SCRIPT") == *'no-such-cmd-xyz ⚠'* ]]; then
    pass "plain table marks the broken bind"
else
    fail "plain table lacks the warning marker"
fi

# --- free-keys ---------------------------------------------------------------

# free-keys excludes used combos case-insensitively: the config binds
# lowercase "a" and uppercase "Q"; both must be absent from the free list.
free_out="$(HOME="$work2" "$SCRIPT" free-keys)"
if grep -q 'SUPER + F1$' <<<"$free_out"; then
    fail "free-keys listed a used SUPER + F1"
else
    pass "free-keys excludes used combos"
fi
if grep -q 'SUPER + a$' <<<"$free_out"; then
    fail "free-keys listed a used SUPER + a"
else
    pass "free-keys excludes the exact-case combo"
fi
if grep -q 'SUPER + q$' <<<"$free_out"; then
    fail "free-keys matched case-sensitively (SUPER + Q bound, q still free)"
else
    pass "free-keys match is case-insensitive"
fi
if grep -q 'SUPER + SHIFT + z$' <<<"$free_out"; then
    pass "free-keys lists free SHIFT combos"
else
    fail "free-keys missing a free SHIFT combo"
fi

# --- rofi --------------------------------------------------------------------

# rofi mode pipes the bind rows into rofi with the launcher theme and markup.
cat >"$work2/rofi" <<'ROFISTUB'
#!/bin/sh
printf '%s\n' "$@" >"$ROFI_ARGS"
cat >"$ROFI_STDIN"
ROFISTUB
chmod +x "$work2/rofi"
if ROFI_ARGS="$work2/rofi-args" ROFI_STDIN="$work2/rofi-stdin" \
    PATH="$work2:$PATH" WAYLAND_DISPLAY=wayland-0 "$SCRIPT" rofi >/dev/null 2>&1; then
    if grep -q 'SUPER + T' "$work2/rofi-stdin" &&
        grep -qx -- '-markup-rows' "$work2/rofi-args"; then
        pass "rofi mode renders the binds in rofi with markup"
    else
        fail "rofi mode output: $(cat "$work2/rofi-stdin" 2>/dev/null) args: $(cat "$work2/rofi-args" 2>/dev/null)"
    fi
else
    fail "rofi mode failed"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
