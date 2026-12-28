# shellcheck shell=bash
# Repository copy of the external/dock monitor layout: the choice is stored
# in hosts/<host>/monitor-profiles.conf (or an override of it) and
# published to ~/.config/hypr/monitor-profiles.conf for monitor-profiles.sh.
[[ -n ${_DILL_DO_TS_DOCK:-} ]] && return 0
_DILL_DO_TS_DOCK=1

repo_dock_conf() {
    printf '%s/hosts/%s/monitor-profiles.conf' "$DILL_DO_TS_DIR" "$HOST_NAME"
}

# Publish the winning dock layout to ~/.config/hypr/monitor-profiles.conf.
# An existing override always wins (published atomically, never copies the
# repo base). Without one, a live file that differs from the base is only
# adopted as an override when it also differs from the last installed digest:
# a live copy matching that digest is an untouched install whose upstream
# base changed, so it is replaced silently.
install_dock_conf() {
    local base live ov row_digest

    base="$(override_base monitor-profiles.conf)" || return 0
    live="${XDG_CONFIG_HOME:-$REAL_HOME/.config}/hypr/monitor-profiles.conf"
    ov="$(override_path monitor-profiles.conf)"

    if [[ -f $ov ]]; then
        override_publish monitor-profiles.conf "$live"
        return 0
    fi
    if [[ ! -r $base ]]; then
        log "no dock layout configured; monitor-profiles.sh will use right"
        return 0
    fi
    if [[ -f $live ]] && ! cmp -s -- "$base" "$live"; then
        row_digest="$(managed_digest_for "$live")"
        if [[ -n $row_digest && $row_digest != - \
            && "$(file_digest "$live")" == "$row_digest" ]]; then
            # Untouched installed copy, upstream base changed: no ask.
            :
        elif (( DRY_RUN )); then
            log "${C_DIM}[dry-run]${C_RESET} live dock layout differs from hosts/$HOST_NAME/monitor-profiles.conf; would ask to adopt it as an override"
        else
            log "Live dock layout differs from hosts/$HOST_NAME/monitor-profiles.conf:"
            diff -u -- "$base" "$live" || true
            if tui_confirm "Adopt the live dock layout as a file override?" no; then
                override_seed monitor-profiles.conf "$live" || true
                if [[ -f $ov ]]; then
                    override_publish monitor-profiles.conf "$live"
                    return 0
                fi
                warn "could not adopt the live dock layout; leaving $live untouched"
                return 1
            fi
            # Declined (or no terminal): copy_file backs up the live file
            # before replacing it with the repo base.
        fi
    fi
    copy_file "$base" "$live" 0644
}
