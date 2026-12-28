#!/usr/bin/env bash
# Mic mute alert driven by pactl subscribe events, not a timer.
# Prints waybar JSON: an icon while the default source is muted, empty
# text otherwise (the module hides itself via hide-empty-text).
set -uo pipefail

print_status() {
    local mute_state
    # Without an audio server pactl fails; treat the mic as unmuted so the
    # module stays hidden instead of crashing or hanging.
    mute_state="$(pactl get-source-mute @DEFAULT_SOURCE@ 2>/dev/null)" || mute_state=""
    if [[ $mute_state == *"Mute: yes"* ]]; then
        printf '{"text":"\uf131","alt":"muted","tooltip":"Microphone muted (click to unmute)","class":"muted"}\n'
    else
        printf '{"text": ""}\n'
    fi
}

if [[ ${1:-} == --once ]]; then
    print_status
    exit 0
fi

print_status
# Re-check on every pulse event line. When there is no audio server,
# pactl subscribe exits at once and the loop ends, so the script does not
# hang. No filtering of event types: a state re-check is cheap and the
# event line format is not part of any contract we rely on.
while IFS= read -r _event_line; do
    print_status
done < <(pactl subscribe 2>/dev/null)
