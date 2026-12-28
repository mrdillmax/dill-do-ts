#!/usr/bin/env bash
# bootstrap.sh hands off to the installer with no flags and no passthrough:
# install.sh keeps only --dry-run/--help (task 111). The test runs a copy of
# bootstrap.sh inside a fake ROOT, so the real installer and the live system
# stay untouched.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

fake="$(mktemp -d)"
trap 'rm -rf "$fake"' EXIT

cp "$ROOT/bootstrap.sh" "$fake/bootstrap.sh"
mkdir -p "$fake/scripts"
# The stub installer logs its argument count: any flag forwarded through the
# handoff makes it non-zero.
# shellcheck disable=SC2016 # the stub expands $* at its own runtime
printf '#!/bin/sh\nprintf "%%s\\n" "$#" >"%s/installer-args"\n' "$fake" >"$fake/installer"
printf '#!/bin/sh\nexit 0\n' >"$fake/scripts/doctor.sh"
chmod +x "$fake/installer" "$fake/scripts/doctor.sh"
: >"$fake/arch-release"

run_bootstrap() {
    BOOTSTRAP_ARCH_RELEASE="$fake/arch-release" \
    BOOTSTRAP_INSTALLER="$fake/installer" \
        bash "$fake/bootstrap.sh" "$@"
}

# Stub curl so the network check succeeds without real network access.
mkdir -p "$fake/netbin"
printf '#!/bin/sh\nexit 0\n' >"$fake/netbin/curl"
chmod +x "$fake/netbin/curl"

# The handoff runs the installer with no arguments and no passthrough flags.
rm -f "$fake/installer-args"
if PATH="$fake/netbin:$PATH" run_bootstrap </dev/null >"$fake/run.log" 2>&1 \
    && [[ $(cat "$fake/installer-args" 2>/dev/null) == 0 ]]; then
    pass "bootstrap hands off to the installer with no flags"
else
    fail "bootstrap handoff: args=$(cat "$fake/installer-args" 2>/dev/null) log=$(tail -1 "$fake/run.log" 2>/dev/null)"
fi

# Removed setup flags are rejected by the option parser.
for removed in --yes -y --no-packages --no-aur --skip-network; do
    if out="$(run_bootstrap "$removed" 2>&1)"; then
        fail "bootstrap accepted removed option $removed: $out"
    elif [[ $out == *"unknown option"* ]]; then
        pass "bootstrap rejects removed option $removed"
    else
        fail "bootstrap $removed failed differently: $out"
    fi
done

# Installer flags are no longer forwarded through "--": the option parser
# rejects them instead of dying inside install.sh.
if out="$(run_bootstrap -- --host laptop 2>&1)"; then
    fail "bootstrap accepted a -- passthrough: $out"
elif [[ $out == *"unknown option"* ]]; then
    pass "bootstrap rejects installer-flag passthrough"
else
    fail "bootstrap passthrough failed differently: $out"
fi

if out="$(run_bootstrap --help 2>&1)"; then
    if [[ $out == *"Usage: ./bootstrap.sh"* && $out != *"-- installer options"* ]]; then
        pass "bootstrap usage drops the installer-options passthrough"
    else
        fail "bootstrap usage is stale: $out"
    fi
else
    fail "bootstrap --help failed"
fi

# stow is a hard install.sh requirement, so a fresh machine missing it must
# be reported by missing_packages (the dry run prints the pacman plan).
bin="$fake/missing-bin"
mkdir -p "$bin"
for tool in bash dirname id makepkg gcc fakeroot git curl jq gum; do
    real="$(command -v "$tool" 2>/dev/null || true)"
    if [[ -n $real && -x $real && $tool != id ]]; then
        ln -s "$real" "$bin/$tool"
    else
        # id must report a normal user: check_host refuses root.
        case "$tool" in
            id) printf '#!/bin/sh\nprintf "1000\\n"\n' >"$bin/id" ;;
            *)  printf '#!/bin/sh\nexit 0\n' >"$bin/$tool" ;;
        esac
        chmod +x "$bin/$tool"
    fi
done
# Prefer the real id when available, but keep it non-root through a wrapper.
# shellcheck disable=SC2016 # the stub expands "$1" and "$@" at its own runtime
printf '#!/bin/sh\nif [ "$1" = "-u" ]; then printf "1000\\n"; else exec /usr/bin/id "$@"; fi\n' \
    >"$bin/id"
chmod +x "$bin/id"
# nmcli is present and stow is intentionally absent.
printf '#!/bin/sh\nexit 0\n' >"$bin/nmcli"
chmod +x "$bin/nmcli"
if out="$(PATH="$bin" BOOTSTRAP_ARCH_RELEASE="$fake/arch-release" \
    BOOTSTRAP_INSTALLER="$fake/installer" \
    bash "$fake/bootstrap.sh" --dry-run 2>&1)"; then
    if grep -q 'missing bootstrap packages:.*stow' <<<"$out"; then
        pass "bootstrap reports a missing stow package"
    else
        fail "bootstrap missed stow: $out"
    fi
else
    fail "bootstrap dry run failed: $out"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
