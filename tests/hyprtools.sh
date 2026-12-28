#!/usr/bin/env bash
# Hypr tools and the working fallbacks: logout, sound and system info.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CC="$ROOT/modules/control-center/.local/bin/dill-do-ts/dill-do-ts-control-center"
SYSINFO="$ROOT/modules/control-center/.local/bin/dill-do-ts/dill-do-ts-system-info"
POWERMENU="$ROOT/modules/rofi/.local/bin/dill-do-ts/powermenu.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin"

printf '#!/bin/sh\necho ran >"%s/hyprshutdown.ran"\n' "$work" >"$work/bin/hyprshutdown"
# Even if hyprshutdown disappears, logout must never reach the real session.
printf '#!/bin/sh\necho ran >"%s/uwsm.ran"\n' "$work" >"$work/bin/uwsm"
printf '#!/bin/sh\necho ran >"%s/hyprpwcenter.ran"\n' "$work" >"$work/bin/hyprpwcenter"
printf '#!/bin/sh\necho ran >"%s/pavucontrol.ran"\n' "$work" >"$work/bin/pavucontrol"
printf '#!/bin/sh\necho ran >"%s/fastfetch.ran"\n' "$work" >"$work/bin/fastfetch"
chmod +x "$work/bin"/*
PATH="$work/bin:$PATH"

(
    # shellcheck source=/dev/null
    source "$POWERMENU"
    # shellcheck disable=SC2329,SC2154 # called by run_cmd; yes comes from powermenu.sh
    confirm_exit() { printf '%s\n' "$yes"; }
    run_cmd --logout
)
if [[ -e $work/uwsm.ran && ! -e $work/hyprshutdown.ran ]]; then
    pass "logout uses uwsm even when hyprshutdown is installed"
else
    fail "logout used the wrong path (hyprshutdown: $(ls "$work/hyprshutdown.ran" 2>/dev/null))"
fi

(
    # shellcheck source=/dev/null
    source "$CC"
    sound_page
)
for _ in {1..20}; do
    [[ -e $work/pavucontrol.ran ]] && break
    sleep 0.05
done
if [[ -e $work/pavucontrol.ran && ! -e $work/hyprpwcenter.ran ]]; then
    pass "Sound prefers pavucontrol even when hyprpwcenter is installed"
else
    fail "Sound used the wrong tool (hyprpwcenter: $(ls "$work/hyprpwcenter.ran" 2>/dev/null), pavucontrol: $(ls "$work/pavucontrol.ran" 2>/dev/null))"
fi

if ! (
    # shellcheck source=/dev/null
    source "$CC"
    # hyprpwcenter was dropped from hyprtools, so it must not satisfy the
    # Sound dependency gate on its own.
    # shellcheck disable=SC2329
    have() { [[ $1 == hyprpwcenter ]]; }
    sound_mixer_available
); then
    pass "Sound no longer treats hyprpwcenter as its mixer"
else
    fail "Sound still accepted hyprpwcenter as its mixer"
fi

(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2329 # called by configuration_page
    pick_icon() { [[ $1 == Configuration ]] && printf 'Sound\n'; }
    # shellcheck disable=SC2329
    sound_page() { printf ran >"$work/sound-page.ran"; }
    # shellcheck disable=SC2329
    ensure_config_dep() { printf called >"$work/sound-install.called"; return 1; }
    # shellcheck disable=SC2329
    have() { [[ $1 == pavucontrol ]]; }
    configuration_page
)
if [[ -e $work/sound-page.ran && ! -e $work/sound-install.called ]]; then
    pass "Sound opens pavucontrol without reinstalling it"
else
    fail "Sound entry tried to install pavucontrol even though it is present"
fi

# The system information script owns data collection and prints plain rows;
# every external query degrades to its own line instead of blanking the view.
printf '#!/bin/sh\nprintf "Hyprland 0.57.0\\n"\n' >"$work/bin/hyprctl"
printf '#!/bin/sh\nprintf "fish, version 3.7.1\\n"\n' >"$work/bin/fish"
printf '#!/bin/sh\nprintf "waybar version 0.16.0\\n"\n' >"$work/bin/waybar"
printf '#!/bin/sh\nprintf "Version: 2.1.2-dirty\\n"\n' >"$work/bin/rofi"
printf '#!/bin/sh\nprintf "kitty 0.51.1 created by Kovid Goyal\\n"\n' >"$work/bin/kitty"
printf '#!/bin/sh\nprintf "6.8.0-test\\n"\n' >"$work/bin/uname"
printf '#!/bin/sh\nprintf "Model name:                              Test CPU\\n"\n' >"$work/bin/lscpu"
printf '#!/bin/sh\nprintf "00:02.0 VGA compatible controller [0300]: First GPU [1234:5678]\\n01:00.0 3D controller [0302]: Second GPU [9abc:def0]\\n"\n' >"$work/bin/lspci"
cat >"$work/bin/df" <<'EOF'
#!/bin/sh
printf '%s\n' \
    'Filesystem Size Used Avail Use% Mount on /' \
    '/dev/test 325G 153G 172G 53% /'
EOF
# shellcheck disable=SC2016 # the stub expands its own arguments at run time
printf '#!/bin/sh\nif [ "$1" = "-Qq" ]; then printf "a\\nb\\nc\\n"; else printf "d\\n"; fi\n' >"$work/bin/pacman"
chmod +x "$work/bin"/*
cat >"$work/meminfo" <<'EOF'
MemTotal:       1048576 kB
MemAvailable:    524288 kB
EOF
full_output="$(
    PATH="$work/bin:$PATH" \
    DILL_DO_TS_SYSTEM_INFO_MEMINFO="$work/meminfo" \
    "$SYSINFO" 2>"$work/sysinfo.err"
)"
sysinfo_rc=$?
if ((sysinfo_rc == 0)) &&
    grep -q '^Kernel · 6\.8\.0-test$' <<<"$full_output" &&
    grep -q '^Hyprland · 0\.57\.0$' <<<"$full_output" &&
    grep -q '^Rofi · 2\.1\.2-dirty$' <<<"$full_output" &&
    grep -q '^Kitty · 0\.51\.1$' <<<"$full_output" &&
    grep -q '^Packages · 3 installed, 1 explicit$' <<<"$full_output" &&
    grep -q '^CPU · Test CPU$' <<<"$full_output" &&
    grep -q '^GPU · First GPU$' <<<"$full_output" &&
    grep -q '^GPU · Second GPU$' <<<"$full_output" &&
    grep -q '^Memory · 0\.5 GiB used of 1\.0 GiB$' <<<"$full_output" &&
    grep -q '^Disk (/) · 172G available, 53% used$' <<<"$full_output"; then
    pass "System information script prints versions and hardware rows"
else
    fail "System information output incomplete (rc=$sysinfo_rc: $(cat "$work/sysinfo.err"); output: $full_output)"
fi

mkdir -p "$work/minimal"
for tool in bash uname awk; do
    ln -s "$(command -v "$tool")" "$work/minimal/$tool"
done
minimal_output="$(
    PATH="$work/minimal" \
    DILL_DO_TS_SYSTEM_INFO_MEMINFO="$work/meminfo" \
    "$SYSINFO" 2>"$work/sysinfo-minimal.err"
)"
sysinfo_minimal_rc=$?
if ((sysinfo_minimal_rc == 0)) &&
    grep -q '^Kernel · 6\.8\.0-test$' <<<"$minimal_output" &&
    grep -q '^Memory · 0\.5 GiB used of 1\.0 GiB$' <<<"$minimal_output" &&
    grep -q '^CPU · unavailable$' <<<"$minimal_output" &&
    grep -q '^GPU · unavailable$' <<<"$minimal_output"; then
    pass "Missing system tools only mark their own rows unavailable"
else
    fail "Missing tool isolation failed (rc=$sysinfo_minimal_rc: $(cat "$work/sysinfo-minimal.err"))"
fi

# The menu owns presentation only: it runs the helper, escapes its plain
# rows for Pango and hands them to show_info.
printf '#!/bin/sh\nprintf "CPU · A & B <C>\\n"\n' >"$work/bin/dill-do-ts-system-info"
chmod +x "$work/bin/dill-do-ts-system-info"
rm -f "$work/picked-docs" "$work/terminal.cmd" "$work/system-info-rows"
(
    # shellcheck source=/dev/null
    source "$CC"
    # Keep a regression that reintroduces the old hyprsysteminfo or
    # fastfetch path hermetic: the test must not launch host tools.
    # shellcheck disable=SC2329
    have() { [[ $1 == hyprsysteminfo ]] && return 1; command -v "$1" >/dev/null 2>&1; }
    # shellcheck disable=SC2329
    ensure_config_dep() { return 0; }
    # shellcheck disable=SC2329
    run_terminal() { printf '%s\n' "$*" >"$work/terminal.cmd"; }
    # shellcheck disable=SC2329
    show_info() { printf '%s\n' "$@" >"$work/system-info-rows"; }
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $work/picked-docs ]] && return 1
        : >"$work/picked-docs"
        printf '%s\n' "System info"
    }
    docs_page
)
if [[ $(cat "$work/system-info-rows" 2>/dev/null) == $'System info\nCPU · A &amp; B &lt;C&gt;' ]] &&
    [[ ! -e $work/terminal.cmd ]]; then
    pass "System info displays escaped helper rows in rofi"
else
    fail "System info did not display escaped helper rows: $(cat "$work/system-info-rows" 2>/dev/null)"
fi

# System info is the only version view: the Docs menu must not offer a
# separate Versions row that repeats most of its output.
rm -f "$work/picked-docs" "$work/docs-specs"
(
    # shellcheck source=/dev/null
    source "$CC"
    # shellcheck disable=SC2329
    show_info() { :; }
    # shellcheck disable=SC2329
    pick_icon() {
        [[ -e $work/picked-docs ]] && return 1
        : >"$work/picked-docs"
        printf '%s\n' "$@" >"$work/docs-specs"
        printf '%s\n' "System info"
    }
    docs_page
)
if grep -q '|System info$' "$work/docs-specs" 2>/dev/null &&
    ! grep -q '|Versions$' "$work/docs-specs" 2>/dev/null; then
    pass "Docs menu offers System info without a duplicate Versions row"
else
    fail "Docs menu version rows are wrong: $(cat "$work/docs-specs" 2>/dev/null)"
fi

# Fallbacks when the Hypr tools are absent: only uwsm and pavucontrol exist.
mkdir -p "$work/fallback"
for tool in uptime sed readlink dirname mktemp basename cat; do
    ln -s "$(command -v "$tool")" "$work/fallback/$tool"
done
printf '#!/bin/sh\necho ran >"%s/fallback/uwsm.ran"\n' "$work" >"$work/fallback/uwsm"
printf '#!/bin/sh\necho ran >"%s/fallback/pavucontrol.ran"\n' "$work" >"$work/fallback/pavucontrol"
chmod +x "$work/fallback/uwsm" "$work/fallback/pavucontrol"

(
    # shellcheck disable=SC2123 # deliberately a one-directory PATH
    PATH="$work/fallback"
    # shellcheck source=/dev/null
    source "$POWERMENU"
    # shellcheck disable=SC2329,SC2154
    confirm_exit() { printf '%s\n' "$yes"; }
    run_cmd --logout
)
if [[ -e $work/fallback/uwsm.ran ]]; then
    pass "logout falls back to uwsm stop"
else
    fail "logout did not reach the uwsm fallback"
fi

(
    # shellcheck disable=SC2123
    PATH="$work/fallback"
    # shellcheck source=/dev/null
    source "$CC"
    sound_page
)
for _ in {1..20}; do
    [[ -e $work/fallback/pavucontrol.ran ]] && break
    sleep 0.05
done
if [[ -e $work/fallback/pavucontrol.ran ]]; then
    pass "Sound works without the Hypr tools"
else
    fail "Sound did not reach the pavucontrol fallback"
fi

# pavucontrol-qt is the last GUI fallback when pavucontrol itself is absent.
mkdir -p "$work/qt"
for tool in uptime sed readlink dirname mktemp basename cat; do
    ln -s "$(command -v "$tool")" "$work/qt/$tool"
done
printf '#!/bin/sh\necho ran >"%s/qt/pavucontrol-qt.ran"\n' "$work" >"$work/qt/pavucontrol-qt"
chmod +x "$work/qt/pavucontrol-qt"

(
    # shellcheck disable=SC2123 # deliberately a one-directory PATH
    PATH="$work/qt"
    # shellcheck source=/dev/null
    source "$CC"
    sound_page
)
for _ in {1..20}; do
    [[ -e $work/qt/pavucontrol-qt.ran ]] && break
    sleep 0.05
done
if [[ -e $work/qt/pavucontrol-qt.ran ]]; then
    pass "Sound falls back to pavucontrol-qt"
else
    fail "Sound did not reach the pavucontrol-qt fallback"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
