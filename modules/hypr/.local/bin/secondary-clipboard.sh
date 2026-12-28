#!/usr/bin/env bash
# Secondary clipboard buffer: one independent slot next to the system
# clipboard. `copy` grabs the selection into the slot without keeping it in
# the main clipboard; `paste` puts the slot on the clipboard only long enough
# for one Ctrl+V, marked sensitive so cliphist ignores it, then restores the
# main clipboard. The slot survives reboots: one file under the state dir.
set -uo pipefail

: "${HOME:?HOME is not set}"
STATE_DIR="${STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/secondary-clipboard}"
SLOT="$STATE_DIR/slot"
RUNTIME="${XDG_RUNTIME_DIR:-/tmp}"

clipboard_mime() {
    local types
    types="$(wl-paste --list-types 2>/dev/null)"
    grep -m1 '^text/plain' <<<"$types" ||
        grep -m1 -x 'image/png' <<<"$types" ||
        head -n1 <<<"$types"
}

restore_clipboard() {
    local mime=$1 saved=$2
    if [[ -n $mime ]]; then
        wl-copy --sensitive --type "$mime" <"$saved" 9>&-
    else
        # Empty main clipboard: restore an empty sensitive offer instead of
        # --clear, which makes cliphist delete the last history item.
        wl-copy --sensitive --type text/plain </dev/null 9>&-
    fi
}

case "${1:-}" in
    copy)
        exec 9>"$RUNTIME/secondary-clipboard.lock"
        flock -n 9 || exit 0

        saved="$(mktemp -p "$RUNTIME")"
        trap 'rm -f "$saved"' EXIT
        mime="$(clipboard_mime)"

        # Terminals copy the selection into primary, and Ctrl+C there sends
        # SIGINT instead of copying.
        class=""
        if command -v jq >/dev/null 2>&1; then
            class="$(hyprctl activewindow -j 2>/dev/null |
                jq -r '.class // ""' 2>/dev/null)"
        fi
        content=""
        case "${class,,}" in
            *term*|kitty|foot|alacritty|konsole|ghostty)
                content="$(wl-paste --primary --no-newline 2>/dev/null)" ||
                    content=""
                ;;
            *)
                # Browsers and editors often update the clipboard on Ctrl+C
                # but not the Wayland primary selection. Save the main
                # clipboard, copy the selection with a real Ctrl+C, then
                # restore the main clipboard.
                if [[ -n $mime ]]; then
                    wl-paste --no-newline --type "$mime" >"$saved" || exit 1
                fi
                previous=""
                [[ $mime == text/* ]] && previous="$(cat "$saved")"
                before_head=""
                if command -v cliphist >/dev/null 2>&1; then
                    before_head="$(cliphist list 2>/dev/null | head -n1 | cut -f1)"
                fi
                sleep 0.2
                hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL", key = "c" })'
                for _ in 1 2 3 4 5 6 7 8 9 10; do
                    sleep 0.1
                    candidate="$(wl-paste --no-newline --type text 2>/dev/null)" ||
                        candidate=""
                    if [[ -n $candidate && $candidate != "$previous" ]]; then
                        content="$candidate"
                        break
                    fi
                done
                if [[ -z $content ]]; then
                    # Ctrl+C produced nothing new (e.g. the app only exposes
                    # primary, or the selection equals the old clipboard).
                    content="$(wl-paste --primary --no-newline 2>/dev/null)" ||
                        content=""
                fi
                # The app's Ctrl+C triggers the cliphist watcher; drop the
                # transient newest entry so it never shows in Super+V.
                if command -v cliphist >/dev/null 2>&1; then
                    for _ in 1 2 3 4 5 6 7 8 9 10; do
                        now_head="$(cliphist list 2>/dev/null | head -n1 | cut -f1)"
                        if [[ -n $now_head && $now_head != "$before_head" ]]; then
                            printf '%s\n' "$now_head" | cliphist delete
                            break
                        fi
                        sleep 0.1
                    done
                fi
                restore_clipboard "$mime" "$saved"
                ;;
        esac

        # An empty selection must not wipe the buffer: keep the old slot.
        [[ -n $content ]] || exit 0
        mkdir -p "$STATE_DIR"
        printf '%s' "$content" >"$SLOT"
        ;;
    paste)
        [[ -s $SLOT ]] || exit 0
        exec 9>"$RUNTIME/secondary-clipboard.lock"
        flock -n 9 || exit 0

        saved="$(mktemp -p "$RUNTIME")"
        trap 'rm -f "$saved"' EXIT
        mime="$(clipboard_mime)"
        if [[ -n $mime ]]; then
            wl-paste --no-newline --type "$mime" >"$saved" || exit 1
        fi

        # --sensitive sets CLIPBOARD_STATE=sensitive, which cliphist store
        # ignores, so the transient slot never enters the history.
        wl-copy --sensitive --type text/plain <"$SLOT" 9>&-
        sleep 0.2
        hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })'
        sleep 1

        restore_clipboard "$mime" "$saved"
        ;;
    *)
        printf 'Usage: %s {copy|paste}\n' "$(basename "$0")" >&2
        exit 2
        ;;
esac
