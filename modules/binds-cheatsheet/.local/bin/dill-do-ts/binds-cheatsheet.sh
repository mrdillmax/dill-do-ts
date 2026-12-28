#!/usr/bin/env bash
# Hyprland keybind cheatsheet generated from the Lua configuration.
#
# Hyprland 0.57 with Lua dispatchers reports opaque numeric arguments in
# `hyprctl binds -j`, so the readable source is the Lua configuration:
#   ~/.config/hypr/hyprland.lua and its bind section files (binds.lua,
#   workspaces.lua).
#
# Output: plain table (default), rofi menu, broken-bind report or free keys.
set -uo pipefail

REAL_HOME="${HOME:?HOME is not set}"
CONFIG="${HYPRLAND_CONFIG:-$REAL_HOME/.config/hypr/hyprland.lua}"

MODE="plain"

usage() {
    cat <<'EOF'
Usage: binds-cheatsheet.sh [command]

  (no command)    aligned table
  rofi            show the table in rofi (falls back to plain)
  broken          list exec binds whose command is missing and duplicate
                  combos across the config and the HyprMod overlay, exit 1
                  when any exist
  free-keys       list unbound SUPER / SUPER + SHIFT key combinations
  -h, --help      this help
EOF
}

die() { printf 'binds-cheatsheet: %s\n' "$*" >&2; exit 1; }

case "${1:-}" in
    "") ;;
    rofi)      MODE="rofi" ;;
    broken)    MODE="broken" ;;
    free-keys) MODE="free" ;;
    -h|--help) usage; exit 0 ;;
    *)         die "unknown command: $1 (see --help)" ;;
esac
if (($# > 1)); then
    die "unexpected argument: $2"
fi

[[ -r $CONFIG ]] || die "cannot read config: $CONFIG"

trim() {
    local value="$1"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    printf '%s' "$value"
}

# Variables from the [VAR] section, e.g. local terminal = "kitty".
declare -A VARS=()

parse_vars() {
    local file="$1" line
    while IFS= read -r line; do
        if [[ $line =~ ^local[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=[[:space:]]*\"(.*)\"[[:space:]]*$ ]]; then
            VARS["${BASH_REMATCH[1]}"]="${BASH_REMATCH[2]}"
        elif [[ $line =~ ^local[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=[[:space:]]*os\.getenv\(\"HOME\"\)[[:space:]]*\.\.[[:space:]]*\"(.*)\"[[:space:]]*$ ]]; then
            VARS["${BASH_REMATCH[1]}"]="$REAL_HOME${BASH_REMATCH[2]}"
        fi
    done <"$file"
}

parse_vars "$CONFIG"

# Split at the first top-level comma, ignoring commas inside quotes/brackets.
split_bind_args() {
    local text="$1"
    local i ch depth=0 quote="" left="" right=""

    for ((i = 0; i < ${#text}; i++)); do
        ch="${text:i:1}"
        if [[ -n $quote ]]; then
            [[ $ch == "$quote" ]] && quote=""
            left+="$ch"
            continue
        fi
        case "$ch" in
            '"'|"'") quote="$ch"; left+="$ch" ;;
            '('|'['|'{') depth=$((depth + 1)); left+="$ch" ;;
            ')'|']'|'}') depth=$((depth - 1)); left+="$ch" ;;
            ,) if ((depth == 0)); then right="${text:i+1}"; break; else left+="$ch"; fi ;;
            *) left+="$ch" ;;
        esac
    done

    printf '%s\t%s\n' "$(trim "$left")" "$(trim "$right")"
}

resolve_expr() {
    local expr
    expr="$(trim "$1")"

    if [[ $expr =~ ^\"(.*)\"$ ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $expr =~ ^\'(.*)\'$ ]]; then
        printf '%s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ -n ${VARS[$expr]:-} ]]; then
        printf '%s' "${VARS[$expr]}"
        return 0
    fi
    printf '%s' "$expr"
}

normalize_key() {
    local expr="$1"
    local dynamic=0 key stripped

    stripped="${expr//mainMod/}"
    stripped="$(printf '%s' "$stripped" | sed 's/"[^"]*"//g; s/'"'"'[^'"'"']*'"'"'//g')"
    if [[ $stripped =~ [A-Za-z_] ]]; then
        dynamic=1
    fi

    key="${expr//mainMod/SUPER}"
    key="${key//\"/}"
    key="${key//\'/}"
    key="${key//../}"
    key="$(printf '%s' "$key" | tr -s ' ')"
    key="$(trim "$key")"
    key="$(printf '%s' "$key" | sed 's/[[:space:]]*+[[:space:]]*/ + /g')"
    if ((dynamic)); then
        key="$(printf '%s' "$key" | sed 's/[^[:space:]]*$/<dynamic>/')"
    fi

    printf '%s\t%s\n' "$key" "$dynamic"
}

# Content of the first balanced (...) call after a prefix, e.g. exec_cmd(...).
extract_call_arg() {
    local text="$1" prefix="$2"
    local rest="${text#*"$prefix"}"
    local i ch depth=0 quote="" inner=""

    [[ $rest == "("* ]] || return 1
    for ((i = 1; i < ${#rest}; i++)); do
        ch="${rest:i:1}"
        if [[ -n $quote ]]; then
            [[ $ch == "$quote" ]] && quote=""
            inner+="$ch"
            continue
        fi
        case "$ch" in
            '"'|"'") quote="$ch"; inner+="$ch" ;;
            '(') depth=$((depth + 1)); inner+="$ch" ;;
            ')') if ((depth == 0)); then break; else depth=$((depth - 1)); inner+="$ch"; fi ;;
            *) inner+="$ch" ;;
        esac
    done

    printf '%s' "$inner"
}

normalize_action() {
    local action
    action="$(trim "$1")"

    if [[ $action == *'hl.dsp.exec_cmd('* ]]; then
        printf 'exec: %s' "$(resolve_expr "$(extract_call_arg "$action" 'hl.dsp.exec_cmd')")"
        return 0
    fi
    if [[ $action == *'window.close()'* ]]; then
        printf 'close window'
        return 0
    fi
    if [[ $action == *'window.float'* ]]; then
        printf 'toggle floating'
        return 0
    fi
    if [[ $action == *'window.fullscreen'* ]]; then
        printf 'toggle fullscreen'
        return 0
    fi
    if [[ $action =~ hl\.dsp\.focus\(\{[^}]*workspace[[:space:]]*=[[:space:]]*\"?([^\"}]+)\"? ]]; then
        printf 'focus workspace %s' "$(trim "${BASH_REMATCH[1]}")"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.window\.move\(\{[^}]*workspace[[:space:]]*=[[:space:]]*\"?([^\"}]+)\"? ]]; then
        printf 'move window to workspace %s' "$(trim "${BASH_REMATCH[1]}")"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.window\.move\(\{[^}]*direction[[:space:]]*=[[:space:]]*\"([a-z]+)\" ]]; then
        printf 'move window %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.focus\(\{[^}]*direction[[:space:]]*=[[:space:]]*\"([a-z]+)\" ]]; then
        printf 'focus %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.workspace\.toggle_special\(\"([^\"]+)\" ]]; then
        printf 'toggle special workspace %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action =~ hl\.dsp\.layout\(\"([^\"]+)\" ]]; then
        printf 'layout %s' "${BASH_REMATCH[1]}"
        return 0
    fi
    if [[ $action == *'window.drag()'* ]]; then
        printf 'drag window'
        return 0
    fi
    if [[ $action == *'window.resize('* ]]; then
        printf 'resize window'
        return 0
    fi
    if [[ $action == *'zoom(-'* ]]; then
        printf 'cursor zoom out'
        return 0
    fi
    if [[ $action == *'zoom('* ]]; then
        if [[ $action == *'zoom()'* ]]; then
            printf 'cursor zoom'
        else
            printf 'cursor zoom in'
        fi
        return 0
    fi
    if [[ $action == 'function('* ]]; then
        printf 'dynamic workspace bind'
        return 0
    fi

    printf '%s' "$action"
}

KEYS=()
ACTIONS=()
DYNAMIC=()
LINES=()
SOURCES=()

collect_binds() {
    local file="$1" line line_number=0 key_expr action_expr key dynamic action rest

    while IFS= read -r line; do
        ((line_number++))
        [[ $line == *'hl.bind('* ]] || continue

        rest="${line#*hl.bind(}"
        IFS=$'\t' read -r key_expr action_expr < <(split_bind_args "$rest")
        [[ -n $key_expr ]] || continue

        IFS=$'\t' read -r key dynamic < <(normalize_key "$key_expr")
        action="$(normalize_action "$action_expr")"

        KEYS+=("$key")
        ACTIONS+=("$action")
        DYNAMIC+=("$dynamic")
        LINES+=("$line_number")
        SOURCES+=("$file")
    done <"$file"
}

# The repo's bind section files live next to the main config and carry the
# binds.
BIND_SECTIONS=(binds workspaces)

# Scan order: section files first (the main binds), then the main config
# (orchestration, no binds of its own), then the optional module files,
# which ship their own bind files next to the main config.
scan_files=()
for section in "${BIND_SECTIONS[@]}"; do
    section_file="${CONFIG%/*}/$section.lua"
    [[ -r $section_file ]] || continue
    scan_files+=("$section_file")
done
scan_files+=("$CONFIG")
for extra in osd recorder emoji nightlight lid; do
    extra_file="${CONFIG%/*}/$extra.lua"
    [[ -r $extra_file ]] && scan_files+=("$extra_file")
done
# Broken mode also scans the HyprMod overlay (docs/adr/0010): binds stack,
# so a repo bind added after an overlay bind fires on top of it, and the
# duplicate report below needs both sources. Other modes keep the repo
# view only.
if [[ $MODE == broken ]]; then
    overlay_file="${CONFIG%/*}/hyprland-gui.lua"
    [[ -r $overlay_file ]] && scan_files+=("$overlay_file")
fi

for scan_file in "${scan_files[@]}"; do
    collect_binds "$scan_file"
done

if ((${#KEYS[@]} == 0)); then
    die "no hl.bind() lines found"
fi

# --------------------------------------------------------------- broken ------

declare -a BROKEN=()
declare -a BROKEN_WORD=()

# Prints the word that cannot run and returns 0, or returns 1 when the
# command is fine. Heuristic: the first word that is neither a VAR=value
# environment prefix nor an option is the command; a word with / is a path.
bind_missing_word() {
    local -a words
    read -ra words <<<"$1"
    local word path
    for word in "${words[@]}"; do
        [[ $word == *=* || $word == -* ]] && continue
        path="${word/#\~/$REAL_HOME}"
        if [[ $path == */* ]]; then
            [[ -x $path ]] && return 1
            printf '%s' "$word"
            return 0
        fi
        command -v "$word" >/dev/null 2>&1 && return 1
        printf '%s' "$word"
        return 0
    done
    return 1
}

compute_broken() {
    local i missing
    for i in "${!KEYS[@]}"; do
        BROKEN[i]=0
        BROKEN_WORD[i]=""
        [[ ${ACTIONS[$i]} == 'exec: '* ]] || continue
        if missing="$(bind_missing_word "${ACTIONS[$i]#exec: }")"; then
            BROKEN[i]=1
            BROKEN_WORD[i]="$missing"
        fi
    done
}

compute_broken

# ---------------------------------------------------------------- broken -----

if [[ $MODE == broken ]]; then
    found=0
    for i in "${!KEYS[@]}"; do
        ((BROKEN[i])) || continue
        printf '  %s  -> %s not found (%s:%s)\n' \
            "${KEYS[$i]}" "${BROKEN_WORD[$i]}" \
            "${SOURCES[$i]##*/}" "${LINES[$i]}"
        found=1
    done

    # Duplicate combos across the scanned files (base sections, main config,
    # module files and, in this mode, the overlay): binds stack in Hyprland,
    # so a combo bound twice fires twice. Name every source, sorted. Dynamic
    # binds carry the <dynamic> placeholder and never collide meaningfully, so
    # they are skipped.
    declare -A dup_sources=()
    for i in "${!KEYS[@]}"; do
        ((DYNAMIC[i])) && continue
        key="${KEYS[$i]}"
        where="${SOURCES[$i]##*/}:${LINES[$i]}"
        if [[ -n ${dup_sources[$key]:-} ]]; then
            dup_sources["$key"]+=$'\n'"$where"
        else
            dup_sources["$key"]="$where"
        fi
    done
    dup_report=()
    for key in "${!dup_sources[@]}"; do
        mapfile -t hits <<<"${dup_sources[$key]}"
        ((${#hits[@]} > 1)) || continue
        joined="$(printf '%s, ' "${hits[@]}")"
        dup_report+=("  $key  -> bound ${#hits[@]} times (${joined%, })")
    done
    if ((${#dup_report[@]})); then
        printf '%s\n' "${dup_report[@]}" | sort
        found=1
    fi

    if ((found)); then
        exit 1
    fi
    printf 'No broken keybinds.\n'
    exit 0
fi

# ------------------------------------------------------------------- free ----

print_free() {
    local i key combo c full skip printed u
    local -a used=()
    local -a candidates=()

    for ((c = 1; c <= 12; c++)); do candidates+=("F$c"); done
    for c in {a..z}; do candidates+=("$c"); done

    # Suffixes of all SUPER binds, e.g. "X" or "SHIFT + X".
    for i in "${!KEYS[@]}"; do
        key="${KEYS[$i]}"
        [[ $key == "SUPER + "* ]] || continue
        used+=("${key#SUPER + }")
    done

    for combo in "SUPER +" "SUPER + SHIFT +"; do
        printed=0
        for c in "${candidates[@]}"; do
            full="$combo $c"
            suffix="${full#SUPER + }"
            skip=0
            for u in "${used[@]}"; do
                [[ ${u,,} == "${suffix,,}" ]] && skip=1 && break
            done
            ((skip)) && continue
            ((printed)) || { printf '%s:\n' "$combo"; printed=1; }
            printf '  %s\n' "$full"
        done
    done
}

# ------------------------------------------------------------------ output ---

print_plain() {
    local i width=4 marker
    for i in "${!KEYS[@]}"; do
        ((${#KEYS[$i]} > width)) && width=${#KEYS[$i]}
    done

    printf '%-*s  %s\n' "$width" "KEYBIND" "ACTION"
    for i in "${!KEYS[@]}"; do
        marker="$([[ ${BROKEN[$i]} == 1 ]] && printf ' ⚠' || printf '')"
        printf '%-*s  %s%s\n' "$width" "${KEYS[$i]}" "${ACTIONS[$i]}" "$marker"
    done
}

rofi_icon_for_key() {
    [[ "${1:-}" == SUPER* ]] && printf '' || printf ''
}

print_rofi() {
    local i icon marker
    local -a rows=()

    for i in "${!KEYS[@]}"; do
        icon="$(rofi_icon_for_key "${KEYS[$i]}")"
        marker="$([[ ${BROKEN[$i]} == 1 ]] && printf ' ⚠' || printf '')"
        rows+=("<span font='JetBrainsMono Nerd Font 13'>${icon}</span>  ${KEYS[$i]}  ${ACTIONS[$i]}${marker}")
    done

    if command -v rofi >/dev/null 2>&1 && [[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]]; then
        printf '%s\n' "${rows[@]}" | rofi -theme "${XDG_CONFIG_HOME:-$HOME/.config}/rofi/launcher.rasi" -dmenu -p "" -no-custom -no-fixed-num-lines -markup-rows \
            -theme-str 'entry { placeholder: "Hyprland binds"; }'
    else
        print_plain
    fi
}

case "$MODE" in
    plain)  print_plain ;;
    rofi)   print_rofi ;;
    free)   print_free ;;
    broken) ;;
esac
