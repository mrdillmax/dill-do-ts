#!/usr/bin/env bash
# Install hyprsnow 1.0.x from crates.io into ~/.local/bin.
#
# The AUR package hyprsnow is still 0.1.6: it reads the old hyprsnow.conf,
# supports one monitor only and respawns flakes at random y positions instead
# of the top edge. Upstream 1.0.4 adds the Lua config, per-monitor surfaces,
# window pile-up and top-edge respawn; the crate on crates.io tracks it.
set -uo pipefail

VERSION="1.0.4"
# crates.io checksum for hyprsnow-1.0.4.crate; bump with VERSION.
EXPECTED_SHA256="e2dbff69051e6c48935040c4fd5fde581d5a849c8c8247213c29d8a048f5c9f7"
CRATE_URL="https://static.crates.io/crates/hyprsnow/hyprsnow-${VERSION}.crate"
DEST_ROOT="$HOME/.local"
DEST_BIN="$DEST_ROOT/bin/hyprsnow"
DRY_RUN=0
ASSUME_YES=0

usage() {
    cat <<'EOF'
Usage: install-hyprsnow.sh [--dry-run] [--yes]

Installs hyprsnow 1.0.4 from crates.io into ~/.local/bin with cargo, instead
of the outdated AUR package (0.1.6). The downloaded crate is verified against
the pinned sha256 before building.

Options:
  --dry-run   print the pinned crate and command, change nothing
  --yes       do not ask for confirmation
  -h, --help  this help

Requires the rustup/cargo toolchain; no sudo and no system package changes.
EOF
}

die() { printf 'hyprsnow: %s\n' "$*" >&2; exit 1; }

while (($#)); do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --yes|-y)  ASSUME_YES=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown option: $1 (see --help)" ;;
    esac
    shift
done

if ((DRY_RUN)); then
    printf ':: [dry-run] download %s\n' "$CRATE_URL"
    printf ':: [dry-run] verify sha256 %s\n' "$EXPECTED_SHA256"
    printf ':: [dry-run] cargo install --path <unpacked>/hyprsnow-%s --locked --root %s --force\n' \
        "$VERSION" "$DEST_ROOT"
    exit 0
fi

if [[ -x $DEST_BIN ]]; then
    current="$("$DEST_BIN" --version 2>/dev/null || true)"
    if [[ $current == "hyprsnow $VERSION" ]]; then
        printf 'ok hyprsnow already installed: %s\n' "$DEST_BIN"
        exit 0
    fi
fi

command -v cargo >/dev/null 2>&1 ||
    die "cargo is required; install the rustup package (sudo pacman -S rustup)"
command -v curl >/dev/null 2>&1 || die "curl is required"
command -v tar >/dev/null 2>&1 || die "tar is required"

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | cut -d' ' -f1
    else
        return 1
    fi
}
command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 ||
    die "sha256sum or shasum is required to verify the download"

if ((!ASSUME_YES)); then
    [[ -t 0 ]] || die "refusing to run without a terminal; pass --yes"
    printf 'Install hyprsnow %s into %s? [y/N]: ' "$VERSION" "$DEST_BIN"
    read -r reply || reply=""
    [[ $reply =~ ^[Yy]([Ee][Ss])?$ ]] || die "not installed"
fi

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

crate="$tmp/hyprsnow-$VERSION.crate"
curl -fsSL "$CRATE_URL" -o "$crate" || die "download failed: $CRATE_URL"
actual="$(sha256_of "$crate")" || die "cannot compute the crate checksum"
if [[ ${actual,,} != "${EXPECTED_SHA256,,}" ]]; then
    die "checksum mismatch for hyprsnow-$VERSION.crate (expected $EXPECTED_SHA256, got $actual)"
fi
printf 'ok crate checksum verified (v%s)\n' "$VERSION"

tar xzf "$crate" -C "$tmp" || die "extract failed"
src="$tmp/hyprsnow-$VERSION"
[[ -f $src/Cargo.toml ]] || die "the crate did not contain hyprsnow-$VERSION/Cargo.toml"

mkdir -p "$DEST_ROOT/bin" || die "cannot create $DEST_ROOT/bin"
cargo install --path "$src" --locked --root "$DEST_ROOT" --force ||
    die "cargo install failed"
[[ -x $DEST_BIN ]] || die "cargo finished but $DEST_BIN is missing"
printf 'ok hyprsnow installed: %s\n' "$DEST_BIN"
printf 'note: remove the outdated AUR package if present: yay -Rns hyprsnow\n'
