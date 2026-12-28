#!/usr/bin/env bash
# Waybar monitoring scripts: failed units, battery and network JSON.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN="$ROOT/modules/waybar/.local/bin/dill-do-ts"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/bat"

printf '#!/bin/sh\ncase "$*" in\n  *--user*--failed*) echo "user1.service loaded failed failed" ;;\n  *--failed*) echo "sys1.service loaded failed failed"; echo "sys2.service loaded failed failed" ;;\nesac\n' >"$work/bin/systemctl"
# shellcheck disable=SC2016 # the stub expands its own $1
printf '#!/bin/sh\necho "wifi:connected:HomeNet:wl0"\n' >"$work/bin/nmcli"
printf '#!/bin/sh\necho "2: wl0    inet 10.0.0.5/24 brd 10.0.0.255 scope global wl0"\n' >"$work/bin/ip"
chmod +x "$work/bin"/*
PATH="$work/bin:$PATH"

printf '42\n' >"$work/bat/capacity"
printf 'Discharging\n' >"$work/bat/status"

out="$(SYSTEMCTL_BIN="$work/bin/systemctl" "$BIN/waybar-units.sh")"
if [[ $out == *' 3"'* ]] && [[ $out == *sys1.service* ]]; then
    pass "failed units are counted and listed"
else
    fail "units output: $out"
fi

mkdir -p "$work/backlight/panel" "$work/emptylight"
printf '40\n' >"$work/backlight/panel/brightness"
printf '100\n' >"$work/backlight/panel/max_brightness"
out="$(BACKLIGHT_DIR="$work/backlight/panel" "$BIN/waybar-brightness.sh" --once)"
if [[ $out == *'40%'* ]]; then
    pass "brightness reports the backlight percentage"
else
    fail "brightness output: $out"
fi
out="$(BACKLIGHT_DIR="$work/emptylight" "$BIN/waybar-brightness.sh" --once)"
if [[ $out == '{"text": ""}' ]]; then
    pass "no backlight produces an empty module"
else
    fail "empty brightness output: $out"
fi

out="$(BAT_DIR="$work/bat" "$BIN/waybar-battery.sh" --once)"
if [[ $out == *'42%'* && $out == *Discharging* ]]; then
    pass "battery reports capacity and state"
else
    fail "battery output: $out"
fi
mkdir -p "$work/empty"
out="$(BAT_DIR="$work/empty" "$BIN/waybar-battery.sh" --once)"
if [[ $out == '{"text": ""}' ]]; then
    pass "no battery produces an empty module"
else
    fail "empty battery output: $out"
fi

# Online: nmcli connectivity check returns "full"
printf '#!/bin/sh\ncase "$*" in\n  *connectivity*check*) echo "full" ;;\n  *device*status*) echo "wifi:connected:HomeNet:wl0" ;;\n  *) ;;\nesac\n' >"$work/bin/nmcli"
out="$(NMCLI_BIN="$work/bin/nmcli" IP_BIN="$work/bin/ip" "$BIN/waybar-network.sh" --once)"
if [[ $out != *HomeNet* && $out == *'"alt":"wifi"'* && $out == *10.0.0.5* ]]; then
    pass "network hides the SSID but keeps the link type and address"
else
    fail "network output: $out"
fi
# No internet: nmcli connectivity check returns non-full
printf '#!/bin/sh\ncase "$*" in\n  *connectivity*check*) echo "" ;;\n  *device*status*) echo "wifi:connected:HomeNet:wl0" ;;\n  *) ;;\nesac\n' >"$work/bin/nmcli"
out="$(NMCLI_BIN="$work/bin/nmcli" IP_BIN="$work/bin/ip" "$BIN/waybar-network.sh" --once)"
if [[ $out == *'"class":"no-internet"'* && $out == *'no internet'* ]]; then
    pass "a connected link without internet changes the icon"
else
    fail "no-internet output: $out"
fi
# Offline: nmcli not available
out="$(NMCLI_BIN=/bin/false "$BIN/waybar-network.sh" --once)"
if [[ $out == *'"alt":"offline"'* && $out == *'"class":"offline"'* ]]; then
    pass "offline still leaves a clickable link icon"
else
    fail "offline network output: $out"
fi

# The streaming modules read their own events; Waybar must not poll them.
CONFIG="$ROOT/modules/waybar/.config/waybar/config.jsonc"
config_json="$(sed -E 's#^[[:space:]]*//.*$##' "$CONFIG")"
if jq -e '."custom/battery" | has("interval") | not' >/dev/null <<<"$config_json" &&
    jq -e '."custom/brightness" | has("interval") | not' >/dev/null <<<"$config_json" &&
    jq -e '."custom/network" | has("interval") | not' >/dev/null <<<"$config_json"; then
    pass "event-driven Waybar modules are not polled"
else
    fail "a streaming Waybar module still has an interval"
fi
if jq -e '."modules-left" | index("hyprland/workspaces")' >/dev/null <<<"$config_json" &&
    jq -e '."modules-left" | index("custom/battery")' >/dev/null <<<"$config_json" &&
    jq -e '(."modules-left" | index("hyprland/workspaces")) < (."modules-left" | index("custom/battery"))' \
        >/dev/null <<<"$config_json" &&
    jq -e '(."modules-left" | index("custom/battery")) < (."modules-left" | index("group/hardware"))' \
        >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("privacy") | not' >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("hyprland/language")' >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("group/status")' >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("tray")' >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("hyprland/window") | not' >/dev/null <<<"$config_json" &&
    jq -e '."modules-left" | index("hyprland/window") | not' >/dev/null <<<"$config_json" &&
    jq -e '."modules-center" | index("group/time")' >/dev/null <<<"$config_json"; then
    pass "the left/right layout follows the island design (no window title)"
else
    fail "the bar layout does not follow the island design"
fi
if jq -e '."height" == 36 and ."margin-top" == 8 and
    ."margin-left" == 8 and ."margin-right" == 8' >/dev/null <<<"$config_json"; then
    pass "the bar keeps the accepted 36px height and 8px margins"
else
    fail "the bar height or margins drifted from the accepted island design"
fi
if jq -e '."group/hardware".modules == ["cpu", "memory", "temperature", "power-profiles-daemon"]' \
        >/dev/null <<<"$config_json" &&
    jq -e '."group/hardware".drawer."transition-duration" == 200' >/dev/null <<<"$config_json" &&
    jq -e '."group/hardware".drawer."empty-if-drawer-empty" | not' >/dev/null <<<"$config_json" &&
    jq -e '."group/zvuk".modules == ["group/media", "pulseaudio#input", "custom/brightness"]' \
        >/dev/null <<<"$config_json" &&
    jq -e '."group/media".modules == ["mpris", "pulseaudio#output"]' \
        >/dev/null <<<"$config_json" &&
    jq -e '."group/zvuk".drawer."empty-if-drawer-empty" == true' >/dev/null <<<"$config_json" &&
    jq -e '."group/link".modules == ["custom/network", "bluetooth"]' >/dev/null <<<"$config_json" &&
    jq -e '."group/link".drawer."empty-if-drawer-empty" | not' >/dev/null <<<"$config_json"; then
    pass "hardware/link keep their leaders visible; zvuk collapses when empty"
else
    fail "the drawer groups are missing or misconfigured"
fi
if jq -e '."group/link".modules | index("bluetooth")' >/dev/null <<<"$config_json" &&
    jq -e '."bluetooth"."format-no-controller" == ""' >/dev/null <<<"$config_json" &&
    jq -e '."bluetooth"."format-disabled" != ""' >/dev/null <<<"$config_json"; then
    pass "the Bluetooth module hides without an adapter and shows a blocked state"
else
    fail "the Bluetooth module is missing or not gated"
fi
if jq -e '."custom/battery" | has("on-click") | not' >/dev/null <<<"$config_json" &&
    jq -e '."custom/network"."on-click" | endswith("--wifi")' >/dev/null <<<"$config_json" &&
    jq -e '."bluetooth"."on-click" | endswith("--bluetooth")' >/dev/null <<<"$config_json"; then
    pass "battery has no click action and link modules open the Control Center"
else
    fail "Waybar click actions are wrong"
fi
if jq -e '."modules-right" | index("mpris") | not' >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("group/zvuk")' >/dev/null <<<"$config_json" &&
    jq -e '."group/zvuk".modules[0] == "group/media"' >/dev/null <<<"$config_json" &&
    jq -e '."group/media".modules == ["mpris", "pulseaudio#output"]' \
        >/dev/null <<<"$config_json" &&
    jq -e '."mpris".format == "{status_icon}"' >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."status-icons" | has("playing")' >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."status-icons" | has("paused")' >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."tooltip-format" == "{dynamic}"' >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."title-len" == 40' >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."dynamic-len" == 64' >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."enable-tooltip-len-limits" == true' >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."on-click" == "swayosd-client --playerctl play-pause || playerctl play-pause"' \
        >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."on-click-middle" == "swayosd-client --playerctl prev || playerctl previous"' \
        >/dev/null <<<"$config_json" &&
    jq -e '."mpris"."on-click-right" == "swayosd-client --playerctl next || playerctl next"' \
        >/dev/null <<<"$config_json"; then
    pass "the media pill is icon-only with a compact tooltip and swayosd click delegation"
else
    fail "the media module is missing or misconfigured"
fi
if jq -e '."modules-left" | index("hyprland/workspaces")' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces".format == "{name}{windows}"' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces"."format-window-separator" == ""' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces"."workspace-taskbar".enable == true' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces"."workspace-taskbar"."max-icons" == 4' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces"."workspace-taskbar"."update-active-window" == true' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces"."workspace-taskbar"."icon-theme" |
        index("breeze-dark")' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces"."workspace-taskbar"."ignore-list" |
        contains(["xdg-desktop-portal-gtk", "hyprland-share-picker"])' >/dev/null <<<"$config_json" &&
    jq -e '."hyprland/workspaces"."workspace-taskbar"."on-click-window" |
        contains("hl.dsp.focus") and contains("address:{address}")' >/dev/null <<<"$config_json"; then
    pass "workspace chips show the number, list window icons and focus on click"
else
    fail "the workspace app indicator is missing or misconfigured"
fi

STYLE="$ROOT/modules/waybar/.config/waybar/style.css"
if ! grep -q 'Font Awesome 7 Free' "$STYLE" &&
    grep -q '#custom-battery' "$STYLE" &&
    grep -q '#custom-brightness' "$STYLE" &&
    grep -q '#custom-network' "$STYLE" &&
    grep -q '#bluetooth' "$STYLE" &&
    grep -q '#mpris' "$STYLE" &&
    grep -q '#power-profiles-daemon' "$STYLE"; then
    pass "status modules share the island style and the icon font is usable"
else
    fail "status modules are unstyled or the woff2 icon font is still named"
fi
if ! grep -q '#hardware.empty' "$STYLE" &&
    ! grep -q '#link.empty' "$STYLE"; then
    pass "hardware and link leader islands never collapse"
else
    fail "a drawer leader island can collapse when its children hide"
fi
single_block="$(grep -B3 -A2 '^#custom-battery {$' "$STYLE")"
single_rhythm="$(grep -A6 '^#language,$' "$STYLE")"
taskbar_block="$(grep -A4 '#workspaces .taskbar-window {' "$STYLE")"
if [[ $single_block == *'padding: 4px 12px;'* ]] &&
    [[ $single_rhythm == *'#tray,'* ]] &&
    [[ $single_rhythm == *'padding: 4px 12px;'* ]] &&
    [[ $taskbar_block == *'margin: 0 0 0 4px;'* ]]; then
    pass "single-module islands (incl. tray) and workspace icons keep the 12px rhythm"
else
    fail "the island edge rhythm or workspace icon spacing is wrong"
fi
win_block="$(grep -A2 'window#waybar {' "$STYLE")"
if grep -q 'Iosevka Aile' "$STYLE" &&
    grep -q 'window#waybar {' "$STYLE" &&
    grep -q 'background-color: transparent' <<<"$win_block" &&
    grep -q 'background-color: @surface_container;' "$STYLE" &&
    ! grep -q 'alpha(@surface_container' "$STYLE" &&
    grep -q 'background-color: @primary;' "$STYLE" &&
    grep -q '#workspaces button.active' "$STYLE" &&
    ! grep -q 'box-shadow: inset' "$STYLE"; then
    pass "the bar is transparent with opaque islands and a primary active fill"
else
    fail "the bar does not follow the island design (transparent/alpha/primary)"
fi
if jq -e '."cpu#alert".format == "" and ."cpu#alert".states.high == 90 and
    (."cpu#alert"."format-high" != null)' >/dev/null <<<"$config_json" &&
    jq -e '."memory#alert".format == "" and ."memory#alert".states.high == 90 and
    (."memory#alert"."format-high" != null)' >/dev/null <<<"$config_json" &&
    jq -e '."temperature#alert".format == "" and
    ."temperature#alert"."critical-threshold" == 85 and
    (."temperature#alert"."format-critical" != null)' >/dev/null <<<"$config_json" &&
    jq -e '."temperature"."critical-threshold" == 80' >/dev/null <<<"$config_json" &&
    jq -e '(."modules-left" | index("group/hardware")) < (."modules-left" | index("cpu#alert"))' \
        >/dev/null <<<"$config_json"; then
    pass "the alert instances hide on an empty format and keep the drawer thresholds"
else
    fail "the alert instances are missing or misconfigured"
fi
if jq -e '."pulseaudio#input"."on-click" | contains("@DEFAULT_AUDIO_SOURCE@") and
    (contains("@DEFAULT_AUDIO_SINK@") | not)' >/dev/null <<<"$config_json"; then
    pass "the mic mute fallback targets the source, not the sink"
else
    fail "pulseaudio#input on-click still falls back to the sink"
fi
if jq -e '."group/status".modules == ["custom/units", "custom/update", "custom/dunst"]' \
        >/dev/null <<<"$config_json" &&
    jq -e '[."custom/units", ."custom/update"] |
        all(."hide-empty-text" == true)' >/dev/null <<<"$config_json" &&
    jq -e '."custom/dunst" | has("hide-empty-text") | not' >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("group/status")' >/dev/null <<<"$config_json" &&
    jq -e '."modules-right" | index("custom/units") | not' >/dev/null <<<"$config_json" &&
    jq -e '."tray"."spacing" == 16' >/dev/null <<<"$config_json" &&
    jq -e '[.. | objects | to_entries[] | select(.key | startswith("format")) | .value |
        select(type == "string") | select(test("  "))] | length == 0' >/dev/null <<<"$config_json"; then
    pass "status island hides quiet units/updates and keeps the 16px rhythm"
else
    fail "the status island module visibility or spacing rhythm is wrong"
fi
if jq -e '."custom/mic"."hide-empty-text" == true and
    (."custom/mic"."exec" | contains("waybar-mic.sh")) and
    (."custom/mic"."on-click" | contains("set-source-mute")) and
    (."custom/mic" | has("interval") | not)' >/dev/null <<<"$config_json"; then
    pass "the mic alert is an event-driven hidden-when-unmuted custom module"
else
    fail "the mic alert module is missing or misconfigured"
fi

# --- waybar-mic.sh: pactl stub answers from a state file ---------------------
export MIC_STATE="$work/mic-state" PACTL_LOG="$work/pactl.log"
# shellcheck disable=SC2016 # the stub expands its own variables at run time
cat >"$work/bin/pactl" <<'STUB'
#!/bin/sh
printf '%s\n' "$1" >>"$PACTL_LOG"
case "$1" in
  get-source-mute) [ -f "$MIC_STATE" ] || exit 1; cat "$MIC_STATE" ;;
  subscribe) printf "Event 'source' #1\n"; exit 0 ;;
esac
STUB
chmod +x "$work/bin/pactl"
printf 'Mute: yes\n' >"$MIC_STATE"
mic_out="$("$BIN/waybar-mic.sh" --once 2>/dev/null)"
if [[ $mic_out == *'f131'* || $mic_out == *$'\uf131'* ]] && [[ $mic_out == *'"class":"muted"'* ]]; then
    pass "the mic alert shows its icon while the source is muted"
else
    fail "the mic alert does not fire on a muted source: $mic_out"
fi
if grep -qx 'get-source-mute' "$PACTL_LOG"; then
    pass "the muted mic check consumed the pactl stub"
else
    fail "the muted mic check did not call the pactl stub"
fi
printf 'Mute: no\n' >"$MIC_STATE"
mic_out="$("$BIN/waybar-mic.sh" --once 2>/dev/null)"
if [[ $mic_out == '{"text": ""}'* ]]; then
    pass "the mic alert hides its text while the source is unmuted"
else
    fail "the mic alert does not hide on an unmuted source: $mic_out"
fi
rm "$MIC_STATE" # no audio server: pactl fails, the script must not crash or hang
mic_out="$("$BIN/waybar-mic.sh" --once 2>/dev/null)"; mic_rc=$?
if ((mic_rc == 0)) && [[ $mic_out == '{"text": ""}'* ]]; then
    pass "the mic alert degrades to hidden without an audio server"
else
    fail "the mic alert misbehaves without an audio server (rc=$mic_rc): $mic_out"
fi
printf 'Mute: yes\n' >"$MIC_STATE"
mic_out="$("$BIN/waybar-mic.sh" 2>/dev/null)"
mic_lines="$(grep -c . <<<"$mic_out")"
if ((mic_lines == 2)); then
    pass "the mic alert re-checks on every pulse event line"
else
    fail "the mic alert event loop printed $mic_lines lines, expected 2"
fi
if grep -qx 'subscribe' "$PACTL_LOG"; then
    pass "the mic event loop consumed the pactl subscribe stub"
else
    fail "the mic event loop did not call the pactl subscribe stub"
fi

# Old autostart entries must move to the explicit managed config path.
AUTOSTART="$ROOT/modules/autostart/.local/bin/dill-do-ts/autostart.sh"
mkdir -p "$work/home/.local/state/dill-do-ts" "$work/autostart-bin" "$work/run"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >>"%s/uwsm.args"\n' "$work" >"$work/autostart-bin/uwsm"
printf '#!/bin/sh\nexit 0\n' >"$work/autostart-bin/waybar"
chmod +x "$work/autostart-bin/uwsm" "$work/autostart-bin/waybar"
state="$work/home/.local/state/dill-do-ts/autostart.tsv"
printf '1\twaybar\tuwsm app -- waybar\n' >"$state"
HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_STATE_HOME="$work/home/.local/state" \
    PATH="$work/autostart-bin:$PATH" "$AUTOSTART" run >/dev/null 2>&1
for _ in {1..20}; do
    [[ -e $work/uwsm.args ]] && break
    sleep 0.05
done
if grep -qF -- "-c $work/home/.config/waybar/config.jsonc" "$state" &&
    grep -qF -- "-s $work/home/.config/waybar/style.css" "$state"; then
    pass "the autostart entry names the managed Waybar config"
else
    fail "the autostart entry was not migrated: $(cat "$state")"
fi
if grep -qF -- "-c $work/home/.config/waybar/config.jsonc" "$work/uwsm.args" 2>/dev/null; then
    pass "Waybar starts with the managed config, not a leftover file"
else
    fail "Waybar started without explicit paths: $(cat "$work/uwsm.args" 2>/dev/null)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
