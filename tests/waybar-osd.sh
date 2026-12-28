#!/usr/bin/env bash
# Waybar handlers delegate to swayosd for the OSD and fall back to wpctl or
# playerctl when the OSD server is absent (task 209).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="$ROOT/modules/waybar/.config/waybar/config.jsonc"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

block() { local name="${1//\//\\/}"; sed -n "/\"$name\": {/,/^  },/p" "$CFG"; }

brightness="$(block 'custom/brightness')"
n_handlers="$(grep -c 'brightness-adjust.sh' <<<"$brightness")"
n_plain="$(grep -cE 'brightness-adjust.sh (up|down)"' <<<"$brightness")"
if [[ $n_handlers == 3 && $n_plain == 3 ]]; then
    pass "all three brightness handlers call brightness-adjust.sh up/down"
else
    fail "brightness handlers wrong: $brightness"
fi

output="$(block 'pulseaudio#output')"
if grep -q 'swayosd-client --output-volume mute-toggle || wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle' <<<"$output" &&
    grep -q 'swayosd-client --output-volume raise || wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+' <<<"$output" &&
    grep -q 'swayosd-client --output-volume lower || wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-' <<<"$output"; then
    pass "output handlers delegate to swayosd with a wpctl fallback"
else
    fail "output handlers wrong: $output"
fi

input="$(block 'pulseaudio#input')"
if grep -q 'swayosd-client --input-volume mute-toggle || wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle' <<<"$input" &&
    grep -q 'swayosd-client --input-volume raise || wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 5%+' <<<"$input" &&
    grep -q 'swayosd-client --input-volume lower || wpctl set-volume @DEFAULT_AUDIO_SOURCE@ 5%-' <<<"$input"; then
    pass "input handlers delegate to swayosd with a wpctl fallback"
else
    fail "input handlers wrong: $input"
fi

media="$(block 'mpris')"
if grep -q 'swayosd-client --playerctl play-pause || playerctl play-pause' <<<"$media" &&
    grep -q 'swayosd-client --playerctl prev || playerctl previous' <<<"$media" &&
    grep -q 'swayosd-client --playerctl next || playerctl next' <<<"$media"; then
    pass "media clicks delegate to swayosd with a playerctl fallback"
else
    fail "media handlers wrong: $media"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
