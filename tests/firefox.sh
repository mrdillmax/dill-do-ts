#!/usr/bin/env bash
# Firefox profile discovery. The chrome CSS only applies when the installer
# writes into the profile directory that actually exists; a made-up name is
# worse than a warning.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

# shellcheck source=/dev/null
source "$ROOT/lib/firefox.sh"

tmp_home="$(mktemp -d)"
trap 'rm -rf "$tmp_home"' EXIT

# 1. XDG layout used by Arch's firefox package.
mkdir -p "$tmp_home/xdg/.config/mozilla/firefox/abc123.default-release"
REAL_HOME="$tmp_home/xdg"
if [[ $(firefox_profile_dir) == abc123.default-release ]]; then
    pass "finds the XDG profile"
else
    fail "XDG profile missed"
fi
if [[ $(firefox_profile_root) == "$tmp_home/xdg/.config/mozilla/firefox" ]]; then
    pass "reports the XDG root"
else
    fail "XDG root is wrong"
fi

# 2. Classic ~/.mozilla layout.
mkdir -p "$tmp_home/classic/.mozilla/firefox/xyz.default"
REAL_HOME="$tmp_home/classic"
if [[ $(firefox_profile_dir) == xyz.default ]]; then
    pass "finds the classic profile"
else
    fail "classic profile missed"
fi

# 3. Flatpak layout.
mkdir -p "$tmp_home/flatpak/.var/app/org.mozilla.firefox/.mozilla/firefox/flat.default-release"
REAL_HOME="$tmp_home/flatpak"
if [[ $(firefox_profile_dir) == flat.default-release ]]; then
    pass "finds the Flatpak profile"
else
    fail "Flatpak profile missed"
fi

# 4. No profile: fail instead of inventing one.
mkdir -p "$tmp_home/empty"
REAL_HOME="$tmp_home/empty"
if firefox_profile_dir >/dev/null; then
    fail "invented a profile that does not exist"
else
    pass "warns when no profile exists"
fi

# 5. Prefer .default-release over .default in the same root.
mkdir -p "$tmp_home/both/.mozilla/firefox/b.default" "$tmp_home/both/.mozilla/firefox/c.default-release"
# shellcheck disable=SC2034  # read by the sourced helpers
REAL_HOME="$tmp_home/both"
if [[ $(firefox_profile_dir) == c.default-release ]]; then
    pass "prefers .default-release"
else
    fail "picked the wrong profile: $(firefox_profile_dir)"
fi

# 6. userContent.css is a rendered template, not a stow symlink: Firefox does
# not load relative @imports from a symlinked userContent.css outside the
# profile.
chrome_src="$ROOT/modules/apps/.config/mozilla/firefox/@FIREFOX_PROFILE_DIR@/chrome"
if [[ -f $chrome_src/userContent.css.in && ! -e $chrome_src/userContent.css ]]; then
    pass "ships userContent.css as a rendered template"
else
    fail "userContent.css must be shipped as userContent.css.in, not linked"
fi

# 7. Website CSS files are imported directly from the real profile
# userContent.css; nested @import inside a symlinked website file does not
# load in Firefox.
if ! grep -rn '@import' "$chrome_src/websites" >/dev/null 2>&1; then
    pass "website CSS files contain no @import"
else
    fail "nested @import found under chrome/websites/"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
