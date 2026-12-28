# shellcheck shell=bash
# Shared headless install.sh --dry-run fixture: stub executables answering
# in the real tools' formats plus the hermetic env -i runner. Source after
# ROOT and $work are set (tests/install-dry-run.sh, tests/override.sh).

install_dry_run_stubs() {
    local work="$1"

    mkdir -p "$work/bin" "$work/home" "$work/tmp"
    # getent maps the fixture user to a home inside the temp tree, so a
    # dry-run leak is visible and a broken DRY_RUN guard cannot touch the
    # live home.
    cat >"$work/bin/Hyprland" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/hyprland.log"
if [[ ${1:-} == --version-json ]]; then
    printf '{"version":"0.57.2"}\n'
fi
exit 0
EOF
    cat >"$work/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/hyprctl.log"
case "${1:-} ${2:-}" in
    "monitors -j") printf '[]\n' ;;
    "version -j") printf '{"version":"0.57.2"}\n' ;;
esac
exit 0
EOF
    cat >"$work/bin/getent" <<'EOF'
#!/usr/bin/env bash
printf 'testuser:x:1000:1000:testuser:%s/home/testuser:/usr/bin/bash\n' "$FAKE_ROOT"
EOF
    cat >"$work/bin/pacman" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_ROOT/pacman.log"
[[ ${1:-} == -Qq ]] && exit 0
exit 1
EOF
    chmod +x "$work/bin/"*
}

# install_dry_run_exec WORK ROOT STATE_HOME [VAR=VAL ...]
install_dry_run_exec() {
    local work="$1" root="$2" state="$3"

    shift 3
    # env -i keeps the run hermetic: no live WAYLAND_DISPLAY, HOST_NAME or
    # GPU profile leaks in; host and GPU detection read the read-only /sys.
    env -i \
        PATH="$work/bin:/usr/bin:/bin" \
        HOME="$work/home" \
        TMPDIR="$work/tmp" \
        USER=testuser \
        XDG_STATE_HOME="$state" \
        XDG_CONFIG_HOME="$work/config" \
        XDG_CACHE_HOME="$work/cache" \
        XDG_DATA_HOME="$work/data" \
        FAKE_ROOT="$work" \
        "$@" \
        bash "$root/install.sh" --dry-run </dev/null
}
