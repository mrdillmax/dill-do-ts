#!/usr/bin/env bash
# install-hyprsnow.sh: pinned crates.io crate, checksum check, cargo install,
# idempotence, and the package-catalog router.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/scripts/install-hyprsnow.sh"
PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/pkg/hyprsnow-1.0.4"
printf '[package]\nname = "hyprsnow"\nversion = "1.0.4"\n' \
    >"$work/pkg/hyprsnow-1.0.4/Cargo.toml"
tar czf "$work/fake.crate" -C "$work/pkg" hyprsnow-1.0.4
fakehash="$(sha256sum "$work/fake.crate" | cut -d' ' -f1)"

# Offline test copy: pin the fake crate's hash instead of the real one.
sed -e "s/^EXPECTED_SHA256=.*/EXPECTED_SHA256=\"$fakehash\"/" \
    "$HELPER" >"$work/install.sh"
if grep -q "EXPECTED_SHA256=\"$fakehash\"" "$work/install.sh"; then
    :
else
    fail "could not rewrite EXPECTED_SHA256 for the fake crate"
    printf '\ninstall-hyprsnow.sh: %d passed, %d failed\n' "$PASS" "$FAIL"
    exit 1
fi

cat >"$work/bin/curl" <<'STUB'
#!/bin/sh
url=""
out=""
next_is_out=0
for a in "$@"; do
    if [ "$next_is_out" = 1 ]; then
        out="$a"
        next_is_out=0
        continue
    fi
    case "$a" in
        -o|--output) next_is_out=1 ;;
        http*) url="$a" ;;
    esac
done
case "$url" in
    *hyprsnow-1.0.4.crate)
        if [ -n "$out" ]; then cat "$FAKE_CRATE" >"$out"; else cat "$FAKE_CRATE"; fi ;;
    *) exit 22 ;;
esac
STUB
cat >"$work/bin/cargo" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$CARGO_LOG"
root=""
prev=""
for a in "$@"; do
    if [ "$prev" = "--root" ]; then root="$a"; fi
    prev="$a"
done
[ -n "$root" ] || { echo "cargo stub: missing --root" >&2; exit 1; }
mkdir -p "$root/bin"
cat >"$root/bin/hyprsnow" <<'BIN'
#!/bin/sh
if [ "${1:-}" = "--version" ]; then
    printf 'hyprsnow 1.0.4\n'
    exit 0
fi
BIN
chmod +x "$root/bin/hyprsnow"
STUB
chmod +x "$work/bin/curl" "$work/bin/cargo"
export FAKE_CRATE="$work/fake.crate"
export CARGO_LOG="$work/cargo.log"
PATH="$work/bin:$PATH"

# --- 1. Dry-run prints the pin and changes nothing.
out="$(HOME="$work/h0" bash "$work/install.sh" --dry-run 2>&1)"
if grep -q 'hyprsnow-1.0.4.crate' <<<"$out" &&
    grep -q "$fakehash" <<<"$out" &&
    [[ ! -e $work/h0/.local/bin/hyprsnow ]]; then
    pass "dry-run prints the crate URL, pin and changes nothing"
else
    fail "dry-run: $(tr '\n' '|' <<<"$out")"
fi

# --- 2. Matching checksum extracts and cargo-installs into ~/.local.
: >"$CARGO_LOG"
out="$(HOME="$work/h1" bash "$work/install.sh" --yes 2>&1)"
if grep -q 'crate checksum verified' <<<"$out" &&
    [[ -x $work/h1/.local/bin/hyprsnow ]] &&
    grep -q -- '--locked' "$CARGO_LOG" &&
    grep -q -- '--force' "$CARGO_LOG" &&
    grep -q -- "--root $work/h1/\.local" "$CARGO_LOG" &&
    grep -q -- '--path .*hyprsnow-1\.0\.4' "$CARGO_LOG"; then
    pass "verified crate is installed with cargo into ~/.local"
else
    fail "happy path: out=$(tr '\n' '|' <<<"$out") cargo=$(cat "$CARGO_LOG" 2>/dev/null)"
fi

# --- 3. The matching installed version skips cargo on the next run.
: >"$CARGO_LOG"
out="$(HOME="$work/h1" bash "$work/install.sh" --yes 2>&1)"
if grep -q 'already installed' <<<"$out" && [[ ! -s $CARGO_LOG ]]; then
    pass "an already-installed 1.0.4 skips download and cargo"
else
    fail "idempotent rerun: out=$(tr '\n' '|' <<<"$out") cargo=$(cat "$CARGO_LOG")"
fi

# --- 4. Wrong checksum aborts before extracting or running cargo.
zeros="$(printf '0%.0s' {1..64})"
sed -e "s/^EXPECTED_SHA256=.*/EXPECTED_SHA256=\"$zeros\"/" \
    "$HELPER" >"$work/bad.sh"
: >"$CARGO_LOG"
out="$(HOME="$work/h2" bash "$work/bad.sh" --yes 2>&1)"
if grep -q 'checksum mismatch' <<<"$out" &&
    [[ ! -e $work/h2/.local/bin/hyprsnow && ! -s $CARGO_LOG ]]; then
    pass "a mismatching crate checksum aborts before cargo"
else
    fail "checksum mismatch: out=$(tr '\n' '|' <<<"$out")"
fi

# --- 5. Missing cargo names the rustup package and installs nothing.
mkdir -p "$work/no-cargo"
for tool in bash sh cat cut mkdir mktemp rm tar sha256sum; do
    ln -s "$(command -v "$tool")" "$work/no-cargo/$tool"
done
ln -s "$work/bin/curl" "$work/no-cargo/curl"
out="$(HOME="$work/h3" PATH="$work/no-cargo" bash "$work/install.sh" --yes 2>&1)"
if [[ $out == *'cargo is required'*'rustup'* &&
    ! -e $work/h3/.local/bin/hyprsnow ]]; then
    pass "missing cargo reports the rustup requirement"
else
    fail "missing cargo: $(tr '\n' '|' <<<"$out")"
fi

# --- 6. The package catalog routes hyprsnow through this script.
mkdir -p "$work/repo/packages" "$work/repo/scripts" "$work/repo/lib" \
    "$work/router-bin"
cp "$ROOT/packages/catalog.tsv" "$work/repo/packages/catalog.tsv"
ln -s "$ROOT/lib/modules.sh" "$work/repo/lib/modules.sh"
cat >"$work/repo/scripts/install-hyprsnow.sh" <<'STUB'
#!/bin/sh
printf '%s\n' "$*" >>"$SCRIPT_LOG"
STUB
chmod +x "$work/repo/scripts/install-hyprsnow.sh"
cat >"$work/router-bin/pacman" <<'STUB'
#!/bin/sh
case "$1" in
    -Qq) exit 1 ;;
    -Slq) exit 0 ;;
    -S) printf '%s\n' "$*" >>"$PACMAN_LOG"; exit 0 ;;
esac
exit 0
STUB
chmod +x "$work/router-bin/pacman"
export SCRIPT_LOG="$work/script-calls"
export PACMAN_LOG="$work/pacman-calls"

router_run() {
    local home="$1"
    (
        export DILL_DO_TS_DIR="$work/repo" DRY_RUN=0 ASSUME_YES=1 HOME="$home"
        export REAL_HOME="$home"
        # Keep the live user's ~/.local/bin (which may hold a real hyprsnow)
        # out of the router run so the "not installed" case stays isolated.
        # shellcheck disable=SC2030,SC2031 # subshell PATH for pacman stub
        export PATH="$work/router-bin:/usr/bin:/bin"
        # shellcheck source=/dev/null
        source "$ROOT/lib/common.sh"
        # shellcheck source=/dev/null
        source "$ROOT/lib/tui.sh"
        # shellcheck source=/dev/null
        source "$ROOT/lib/packages.sh"
        # shellcheck disable=SC2034 # read by install_packages
        SELECTED_APPLICATIONS=(hyprsnow)
        install_packages
    )
}

: >"$SCRIPT_LOG"
out="$(router_run "$work/router-home" 2>&1)"
if grep -q -- '--yes' "$SCRIPT_LOG" && ! grep -q 'pacman' "$PACMAN_LOG" 2>/dev/null; then
    pass "the package picker runs install-hyprsnow.sh, not an AUR helper"
else
    fail "catalog routing: calls=$(cat "$SCRIPT_LOG" 2>/dev/null) out=$(tr '\n' '|' <<<"$out")"
fi

mkdir -p "$work/router-home/.local/bin"
printf '#!/bin/sh\necho "hyprsnow 1.0.4"\n' >"$work/router-home/.local/bin/hyprsnow"
chmod +x "$work/router-home/.local/bin/hyprsnow"
: >"$SCRIPT_LOG"
out="$(router_run "$work/router-home" 2>&1)"
if grep -q 'already installed' <<<"$out" && [[ ! -s $SCRIPT_LOG ]]; then
    pass "the picker treats a local hyprsnow 1.x as installed"
else
    fail "installed check: calls=$(cat "$SCRIPT_LOG") out=$(tr '\n' '|' <<<"$out")"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
