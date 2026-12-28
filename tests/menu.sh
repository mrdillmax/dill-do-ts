#!/usr/bin/env bash
# Menu entries call the lib/ actions in-process; no install.sh flag is built.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/repo/scripts" "$work/repo/modules/hyprtools"
printf 'DESCRIPTION="tools"\nPACKAGES=(tool-pkg)\nSERVICES=()\nREQUIRES=()\n' \
    >"$work/repo/modules/hyprtools/module.conf"
printf '#!/bin/sh\nprintf "doctor|%%s\\n" "$*" >"%s"\n' "$work/doctor-args" \
    >"$work/repo/scripts/doctor.sh"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >"%s"\n' "$work/hooks-args" \
    >"$work/repo/scripts/install-hooks.sh"
# A surviving install.sh child would prove the menu still shells out.
printf '#!/bin/sh\nprintf invoked >"%s"\n' "$work/install-called" \
    >"$work/repo/install.sh"
chmod +x "$work/repo/scripts/doctor.sh" \
    "$work/repo/scripts/install-hooks.sh" \
    "$work/repo/install.sh"

export DILL_DO_TS_DIR="$work/repo"
export XDG_STATE_HOME="$work/state"
# shellcheck source=/dev/null
source "$ROOT/lib/common.sh"
# shellcheck source=/dev/null
source "$ROOT/lib/menu.sh"

# shellcheck disable=SC2034 # read by menu actions
DRY_RUN=0

# Uninstall runs the lib function in this process, not an install.sh child.
uninstall_run() { printf 'called|%s\n' "$*" >"$work/uninstall-args"; }
out="$(menu_action uninstall 2>&1)"
if [[ $(cat "$work/uninstall-args" 2>/dev/null) == "called|" ]] &&
    [[ ! -e $work/install-called ]] && [[ $out != *"no action"* ]]; then
    pass "the Uninstall item calls uninstall_run in-process"
else
    fail "uninstall menu action: ${out} / $(cat "$work/uninstall-args" 2>/dev/null)"
fi

# The modules entry runs the configuration stage and its finishing steps.
install_config_files() { printf 'config\n' >>"$work/calls"; }
finish_install() { printf 'finish\n' >>"$work/calls"; }
menu_action modules >/dev/null 2>&1
if [[ $(cat "$work/calls" 2>/dev/null) == $'config\nfinish' ]]; then
    pass "the modules item installs configuration in-process"
else
    fail "modules action calls: $(cat "$work/calls" 2>/dev/null)"
fi

# Read-only helper scripts run directly, with no flag translation.
menu_action doctor >/dev/null 2>&1
if [[ $(cat "$work/doctor-args" 2>/dev/null) == "doctor|" ]] &&
    [[ ! -e $work/install-called ]]; then
    pass "the Doctor item runs scripts/doctor.sh directly"
else
    fail "doctor action: $(cat "$work/doctor-args" 2>/dev/null)"
fi

# The dry-run toggle reaches module and helper scripts as --dry-run.
DRY_RUN=1
menu_action hooks >/dev/null 2>&1
if grep -qx -- '--dry-run' "$work/hooks-args" 2>/dev/null; then
    pass "the menu forwards --dry-run to helper scripts"
else
    fail "dry-run forwarding: $(cat "$work/hooks-args" 2>/dev/null)"
fi
# shellcheck disable=SC2034 # read by menu actions
DRY_RUN=0

# Removing selected modules is its own menu entry, not the full uninstall.
if grep -q '^remove-modules|' <<< "$(menu_items_for maintenance)"; then
    pass "the maintenance menu offers module removal"
else
    fail "the maintenance menu has no module removal entry"
fi

# The HyprMod launcher (task 213) rides on the maintenance menu and appears
# only while the settings app is installed: presence with a stub on PATH,
# absence under an explicit PATH without it.
mkdir -p "$work/bin" "$work/emptybin"
printf '#!/bin/sh\nprintf ran >"%s/hyprmod-args"\n' "$work" >"$work/bin/hyprmod"
chmod +x "$work/bin/hyprmod"
if (export PATH="$work/bin:$PATH"; grep -q '^hyprmod|' <<< "$(menu_items_for maintenance)"); then
    pass "the maintenance menu offers HyprMod when installed"
else
    fail "the maintenance menu hides HyprMod despite the installed app"
fi
if (
    # shellcheck disable=SC2030 # the stub-less PATH is scoped to this subshell
    export PATH="$work/emptybin"
    rows="$(menu_items_for maintenance)"
    export PATH="$work/emptybin:/usr/bin:/bin"
    ! grep -q '^hyprmod|' <<<"$rows"
); then
    pass "the maintenance menu hides HyprMod when it is missing"
else
    fail "the maintenance menu shows HyprMod without the app installed"
fi
# The dispatch arm launches the app detached and keeps the menu alive.
(
    # shellcheck disable=SC2030,SC2031 # the stub dir must win only here
    export PATH="$work/bin:$PATH"
    menu_action hyprmod
)
for _ in {1..20}; do
    [[ -e $work/hyprmod-args ]] && break
    sleep 0.05
done
if [[ -e $work/hyprmod-args ]]; then
    pass "the HyprMod menu action launches the settings app"
else
    fail "the HyprMod menu action did not launch the app"
fi
rm -f "$work/bin/hyprmod" "$work/hyprmod-args"

mkdir -p "$work/state/dill-do-ts"
printf 'link\t/home/x/.config/a\t%s/modules/demo/.config/a\t-\t-\n' "$work/repo" \
    >"$work/state/dill-do-ts/managed.tsv"
(
    capture="$work/remove-args"
    # shellcheck disable=SC2329,SC2034 # read by menu_action_remove_modules
    tui_checklist() { printf '%s\n' "$@" >"$work/choices"; TUI_SELECTION=("demo"); }
    # shellcheck disable=SC2329
    tui_confirm() { return 0; }
    # shellcheck disable=SC2329
    uninstall_run() { printf '%s|%s\n' "$1" "$REMOVE_PACKAGES" >"$capture"; }
    menu_action_remove_modules
)
if [[ $(cat "$work/remove-args" 2>/dev/null) == "demo|1" ]]; then
    pass "module removal passes the selection and sets package removal"
else
    fail "module removal command: $(cat "$work/remove-args" 2>/dev/null)"
fi
if grep -q 'hyprtools' "$work/choices" 2>/dev/null; then
    pass "fileless modules are offered for removal"
else
    fail "fileless module missing from the removal list"
fi

# Restoring a backup date from the menu reaches restore_run without any
# DO_SYSTEM flag; system rows are handled inside restore_run.
DO_SYSTEM=0
tui_input() { printf '%s\n' '2099-01-01_000001'; }
restore_run() { printf 'restore|%s|%s\n' "$1" "${DO_SYSTEM:-unset}" >"$work/restore-args"; }
menu_action restore-date >/dev/null 2>&1
if [[ $(cat "$work/restore-args" 2>/dev/null) == "restore|2099-01-01_000001|0" ]]; then
    pass "the restore-date menu item calls restore_run with DO_SYSTEM=0"
else
    fail "restore-date menu action: $(cat "$work/restore-args" 2>&1)"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
