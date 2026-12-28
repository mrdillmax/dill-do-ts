#!/usr/bin/env bash
# Seasonal control and settings for the hyprsnow overlay.
#
# State lives in $STATE_DIR/hyprsnow.conf (master switch, snow months and all
# overlay settings). The control center edits it through `get`/`set`/`preset`;
# the Lua and legacy configs are generated from it on every change, so hand
# edits never drift from the menu and the running overlay hot-reloads.
set -uo pipefail

REAL_HOME="${HOME:?HOME is not set}"
STATE_DIR="${STATE_DIR:-${XDG_STATE_HOME:-$REAL_HOME/.local/state}/dill-do-ts}"
STATE_FILE="$STATE_DIR/hyprsnow.conf"
BACKUP_DIR="$STATE_DIR/hyprsnow-backup"
LOG_FILE="$STATE_DIR/hyprsnow.log"
CONFIG_HOME="${XDG_CONFIG_HOME:-$REAL_HOME/.config}"
CONFIG_LUA="$CONFIG_HOME/hypr/hyprsnow.lua"
CONFIG_LEGACY="$CONFIG_HOME/hypr/hyprsnow.conf"

DEFAULT_MONTHS="12,1,2"

die() { printf 'snow: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# Prefer the crates.io build in ~/.local/bin over a stale AUR binary in
# /usr/bin when the session PATH puts system directories first.
hyprsnow_bin() {
    if [[ -x $REAL_HOME/.local/bin/hyprsnow ]]; then
        printf '%s' "$REAL_HOME/.local/bin/hyprsnow"
    elif have hyprsnow; then
        command -v hyprsnow
    else
        return 1
    fi
}

usage() {
    cat <<'EOF'
Usage: snow.sh <start|stop|restart|status|toggle|enable|disable|
               months [LIST]|preset NAME|get KEY|set KEY VALUE|autostart|render>

  start       start hyprsnow when enabled and in the snow months
  stop        stop a running hyprsnow now
  restart     stop and start again if enabled and in season
  status      show the switch, months and daemon state
  toggle      flip the master switch and apply it now
  enable      turn seasonal snow on
  disable     turn seasonal snow off and stop it
  months      show the snow months or set them, e.g. `months 11,12,1,2,3`
  preset      apply default|calm|blizzard|flat
  get KEY     print one setting
  set K V     validate and store one setting (regenerates the configs)
  autostart   Hyprland login hook (starts only in season)
  render      regenerate both configs from saved state (installer hook)

Settings are edited from the control center: Configuration -> Winter snow.
State:  ~/.local/state/dill-do-ts/hyprsnow.conf
Config: ~/.config/hypr/hyprsnow.lua (and hyprsnow.conf for AUR 0.1.6)
EOF
}

valid_key() {
    case "$1" in
        ENABLED|MONTHS|INTENSITY|SIZE_MIN|SIZE_MAX|SPEED_MIN|SPEED_MAX|DRIFT|\
        WIND|GUSTS|TURBULENCE|DEPTH|CRYSTALS|COLOR|MAX_OPACITY|PILE_HEIGHT|\
        MELT_TIME|WINDOW_COLLISION|CURSOR|CURSOR_RADIUS|FPS|LAYER|\
        SHOW_ON_FULLSCREEN) return 0 ;;
        *) return 1 ;;
    esac
}

valid_months() {
    [[ $1 =~ ^([1-9]|1[0-2])(,([1-9]|1[0-2]))*$ ]]
}

is_number() {
    [[ $1 =~ ^-?[0-9]+([.][0-9]+)?$ ]]
}

in_range() {
    is_number "$1" && awk -v v="$1" -v lo="$2" -v hi="$3" \
        'BEGIN { exit !(v >= lo && v <= hi) }'
}

is_int_range() {
    [[ $1 =~ ^[0-9]+$ ]] && ((10#$1 >= $2 && 10#$1 <= $3))
}

value_ok() {   # key value
    case "$1" in
        ENABLED|CRYSTALS|WINDOW_COLLISION|CURSOR|SHOW_ON_FULLSCREEN)
            [[ $2 =~ ^[01]$ ]] ;;
        MONTHS) valid_months "$2" ;;
        INTENSITY) is_int_range "$2" 1 10 ;;
        FPS) is_int_range "$2" 0 1000 ;;
        SIZE_MIN|SIZE_MAX) in_range "$2" 0.3 200 ;;
        SPEED_MIN|SPEED_MAX) in_range "$2" 1 5000 ;;
        DRIFT) in_range "$2" 0 1000 ;;
        WIND) in_range "$2" -2000 2000 ;;
        GUSTS|TURBULENCE) in_range "$2" 0 10 ;;
        DEPTH|MAX_OPACITY) in_range "$2" 0 1 ;;
        COLOR) [[ $2 =~ ^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6})$ ]] ;;
        PILE_HEIGHT) in_range "$2" 0 200 ;;
        MELT_TIME) in_range "$2" 1 86400 ;;
        CURSOR_RADIUS) in_range "$2" 10 1000 ;;
        LAYER) [[ $2 == overlay || $2 == top || $2 == bottom || \
            $2 == background || $2 == both ]] ;;
        *) return 1 ;;
    esac
}

default_snow_settings() {
    INTENSITY=2
    SIZE_MIN=1.5
    SIZE_MAX=3.5
    SPEED_MIN=30.0
    SPEED_MAX=80.0
    DRIFT=20.0
    WIND=0.0
    GUSTS=1.0
    TURBULENCE=1.0
    DEPTH=1.0
    CRYSTALS=1
    COLOR="#eaf4ff"
    MAX_OPACITY=0.55
    PILE_HEIGHT=12.0
    MELT_TIME=300.0
    WINDOW_COLLISION=1
    CURSOR=1
    CURSOR_RADIUS=80.0
    FPS=60
    LAYER=overlay
    SHOW_ON_FULLSCREEN=0
}

load_state() {
    ENABLED=1
    MONTHS="$DEFAULT_MONTHS"
    default_snow_settings
    [[ -r $STATE_FILE ]] || return 0
    local key value
    while IFS='=' read -r key value; do
        [[ -z $key || $key == \#* ]] && continue
        if valid_key "$key" && value_ok "$key" "$value"; then
            printf -v "$key" '%s' "$value"
        else
            printf 'snow: ignoring invalid setting %s=%s in %s\n' \
                "$key" "$value" "$STATE_FILE" >&2
        fi
    done <"$STATE_FILE"
}

save_state() {
    mkdir -p -- "$STATE_DIR" || die "cannot create $STATE_DIR"
    local tmp
    tmp="$(mktemp "$STATE_FILE.XXXXXX")" || die "cannot write state"
    {
        printf '# Written by snow.sh (switch, months and overlay settings).\n'
        printf 'ENABLED=%s\n' "$ENABLED"
        printf 'MONTHS=%s\n' "$MONTHS"
        printf 'INTENSITY=%s\n' "$INTENSITY"
        printf 'SIZE_MIN=%s\n' "$SIZE_MIN"
        printf 'SIZE_MAX=%s\n' "$SIZE_MAX"
        printf 'SPEED_MIN=%s\n' "$SPEED_MIN"
        printf 'SPEED_MAX=%s\n' "$SPEED_MAX"
        printf 'DRIFT=%s\n' "$DRIFT"
        printf 'WIND=%s\n' "$WIND"
        printf 'GUSTS=%s\n' "$GUSTS"
        printf 'TURBULENCE=%s\n' "$TURBULENCE"
        printf 'DEPTH=%s\n' "$DEPTH"
        printf 'CRYSTALS=%s\n' "$CRYSTALS"
        printf 'COLOR=%s\n' "$COLOR"
        printf 'MAX_OPACITY=%s\n' "$MAX_OPACITY"
        printf 'PILE_HEIGHT=%s\n' "$PILE_HEIGHT"
        printf 'MELT_TIME=%s\n' "$MELT_TIME"
        printf 'WINDOW_COLLISION=%s\n' "$WINDOW_COLLISION"
        printf 'CURSOR=%s\n' "$CURSOR"
        printf 'CURSOR_RADIUS=%s\n' "$CURSOR_RADIUS"
        printf 'FPS=%s\n' "$FPS"
        printf 'LAYER=%s\n' "$LAYER"
        printf 'SHOW_ON_FULLSCREEN=%s\n' "$SHOW_ON_FULLSCREEN"
    } >"$tmp"
    chmod 0600 "$tmp"
    mv -f -- "$tmp" "$STATE_FILE"
}

bool_lua() {
    if [[ $1 == 1 ]]; then printf 'true'; else printf 'false'; fi
}

render_lua() {
    cat <<EOF
-- hyprsnow.lua — generated by snow.sh from the dill-do-ts snow settings
--
-- Change these values in the control center (Configuration -> Winter snow)
-- or with \`snow.sh set KEY VALUE\`; manual edits are replaced on the next
-- change. Every key is documented in the upstream hyprsnow README.
return {
    intensity = $INTENSITY,
    size_min = $SIZE_MIN,
    size_max = $SIZE_MAX,
    speed_min = $SPEED_MIN,
    speed_max = $SPEED_MAX,
    drift = $DRIFT,
    wind = $WIND,
    gusts = $GUSTS,
    turbulence = $TURBULENCE,
    depth = $DEPTH,
    crystals = $(bool_lua "$CRYSTALS"),
    color = "$COLOR",
    max_opacity = $MAX_OPACITY,
    pile_height = $PILE_HEIGHT,
    melt_time = $MELT_TIME,
    window_collision = $(bool_lua "$WINDOW_COLLISION"),
    cursor = $(bool_lua "$CURSOR"),
    cursor_radius = $CURSOR_RADIUS,
    fps = $FPS,
    layer = "$LAYER",
    show_on_fullscreen = $(bool_lua "$SHOW_ON_FULLSCREEN"),
}
EOF
}

render_legacy() {
    cat <<EOF
# hyprsnow.conf — generated by snow.sh for the outdated AUR 0.1.6 package
#
# Upstream 1.0+ reads hyprsnow.lua and ignores this file; run
# scripts/install-hyprsnow.sh to replace the AUR package with 1.0.4. Kept so a
# stale AUR binary still respects the settings instead of falling back to its
# opaque defaults.
general {
    intensity = $INTENSITY
    size_min = $SIZE_MIN
    size_max = $SIZE_MAX
    speed_min = $SPEED_MIN
    speed_max = $SPEED_MAX
    drift = $DRIFT
    max_opacity = $MAX_OPACITY
}
EOF
}

write_config_file() {   # src target
    local src="$1" target="$2" stamp
    if [[ -r $target && ! -L $target ]] && cmp -s -- "$src" "$target"; then
        return 0
    fi
    if [[ ${HYPRSNOW_NO_BACKUP:-0} != 1 && -e $target && ! -L $target ]]; then
        stamp="$(date +%Y-%m-%d_%H%M%S)"
        mkdir -p -- "$BACKUP_DIR" 2>/dev/null || true
        cp -a -- "$target" "$BACKUP_DIR/$(basename "$target").$stamp" \
            2>/dev/null || true
    fi
    mkdir -p -- "${target%/*}" || return 1
    # Older installs linked the config into the repository; never write
    # through the link, it would edit the checkout instead of the live file.
    [[ -L $target ]] && rm -f -- "$target"
    install -m 0644 -- "$src" "$target"
}

apply_config() {
    local tmp_lua tmp_legacy
    tmp_lua="$(mktemp)" || die "cannot write config"
    tmp_legacy="$(mktemp)" || die "cannot write config"
    render_lua >"$tmp_lua"
    render_legacy >"$tmp_legacy"
    write_config_file "$tmp_lua" "$CONFIG_LUA" || die "cannot write $CONFIG_LUA"
    write_config_file "$tmp_legacy" "$CONFIG_LEGACY" || die "cannot write $CONFIG_LEGACY"
    rm -f -- "$tmp_lua" "$tmp_legacy"
}

current_month() { date +%-m; }

in_season() {
    local month
    month="$(current_month)"
    case ",$MONTHS," in
        *",$month,"*) return 0 ;;
        *) return 1 ;;
    esac
}

should_run() {
    [[ $ENABLED == 1 ]] && in_season
}

running_pid() {
    have pgrep || return 1
    pgrep -x hyprsnow 2>/dev/null | head -n1
}

is_running() {
    [[ -n $(running_pid || true) ]]
}

warn_old_hyprsnow() {
    local bin version
    bin="$(hyprsnow_bin)" || return 0
    version="$("$bin" --version 2>/dev/null || true)"
    if [[ $version =~ ^hyprsnow[[:space:]]+(0\.[^[:space:]]+) ]]; then
        printf 'snow: hyprsnow %s is outdated (single monitor, random respawn); run scripts/install-hyprsnow.sh\n' \
            "${BASH_REMATCH[1]}" >&2
    fi
}

start_process() {
    local bin
    if is_running; then return 0; fi
    if ! bin="$(hyprsnow_bin)"; then
        printf 'snow: hyprsnow is not installed; run scripts/install-hyprsnow.sh\n' >&2
        return 1
    fi
    warn_old_hyprsnow
    mkdir -p -- "$STATE_DIR" || return 1
    if have setsid; then
        (setsid "$bin" </dev/null >>"$LOG_FILE" 2>&1 &)
    else
        (nohup "$bin" </dev/null >>"$LOG_FILE" 2>&1 &)
    fi
}

stop_process() {
    is_running || return 0
    if have pkill; then
        pkill -x hyprsnow >/dev/null 2>&1 || true
    else
        local pid
        pid="$(running_pid || true)"
        [[ -n $pid ]] && kill "$pid" 2>/dev/null || true
    fi
}

show_status() {
    local state="disabled" season="out of season" daemon="stopped" pid=""
    load_state
    [[ $ENABLED == 1 ]] && state="enabled"
    in_season && season="in season"
    pid="$(running_pid || true)"
    [[ -n $pid ]] && daemon="running (pid $pid)"
    printf 'snow: %s (%s, months %s)\ndaemon: %s\nconfig: %s\n' \
        "$state" "$season" "$MONTHS" "$daemon" "$CONFIG_LUA"
}

set_enabled() {
    local value="$1" message="Winter snow"
    load_state
    if [[ $value == 1 ]]; then
        # Start before recording the switch so a failed start keeps it off.
        if in_season; then
            start_process || return 1
            ENABLED=1
            save_state
            apply_config
            printf '%s enabled\n' "$message"
        else
            ENABLED=1
            save_state
            apply_config
            printf '%s enabled (starts in months %s)\n' "$message" "$MONTHS"
        fi
    else
        ENABLED=0
        save_state
        stop_process
        printf '%s disabled\n' "$message"
    fi
}

apply_preset() {
    default_snow_settings
    case "$1" in
        default) ;;
        calm)
            INTENSITY=1
            MAX_OPACITY=0.4
            SPEED_MAX=50.0
            GUSTS=0.5
            TURBULENCE=0.5
            ;;
        blizzard)
            INTENSITY=10
            MAX_OPACITY=0.85
            WIND=220.0
            GUSTS=2.0
            SPEED_MIN=60.0
            SPEED_MAX=140.0
            PILE_HEIGHT=20.0
            ;;
        flat)
            DEPTH=0.0
            CRYSTALS=0
            GUSTS=0.0
            TURBULENCE=0.0
            PILE_HEIGHT=0.0
            CURSOR=0
            ;;
        *) return 1 ;;
    esac
}

# Default command is status.
command="${1:-status}"
shift || true

case "$command" in
    autostart)
        load_state
        apply_config
        should_run || exit 0
        have hyprsnow || exit 0
        start_process
        ;;
    render)
        load_state
        apply_config
        ;;
    start)
        load_state
        [[ $ENABLED == 1 ]] || die "disabled; enable it with: snow.sh enable"
        in_season || die "outside the snow months ($MONTHS); set them with: snow.sh months LIST"
        apply_config
        start_process || exit 1
        printf 'Snow started\n'
        ;;
    stop)
        stop_process
        printf 'Snow stopped\n'
        ;;
    restart)
        load_state
        apply_config
        if should_run; then
            stop_process
            start_process || exit 1
            printf 'Snow restarted\n'
        else
            stop_process
            printf 'Snow is off (disabled or out of season)\n'
        fi
        ;;
    toggle)
        load_state
        if [[ $ENABLED == 1 ]]; then
            set_enabled 0
        else
            set_enabled 1 || exit 1
        fi
        ;;
    enable|on)
        set_enabled 1 || exit 1
        ;;
    disable|off)
        set_enabled 0
        ;;
    months)
        load_state
        if [[ -z ${1:-} ]]; then
            printf '%s\n' "$MONTHS"
            exit 0
        fi
        valid_months "$1" || die "months must be comma-separated numbers 1-12 (got '$1')"
        MONTHS="$1"
        save_state
        apply_config
        if should_run; then
            start_process || exit 1
        else
            stop_process
        fi
        printf 'Snow months: %s\n' "$MONTHS"
        ;;
    preset)
        load_state
        apply_preset "${1:-}" || die "unknown preset: ${1:-} (use default, calm, blizzard or flat)"
        save_state
        apply_config
        printf 'Preset: %s\n' "$1"
        ;;
    get)
        [[ -n ${1:-} ]] || die "usage: snow.sh get KEY"
        key="${1^^}"
        valid_key "$key" || die "unknown setting: $1"
        load_state
        printf '%s\n' "${!key}"
        ;;
    set)
        [[ -n ${1:-} && -n ${2:-} ]] || die "usage: snow.sh set KEY VALUE"
        key="${1^^}"
        valid_key "$key" || die "unknown setting: $1"
        load_state
        value_ok "$key" "$2" || die "invalid value for $key: $2"
        printf -v "$key" '%s' "$2"
        save_state
        apply_config
        printf '%s=%s\n' "$key" "$2"
        ;;
    status)
        show_status
        ;;
    -h|--help|help)
        usage
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
