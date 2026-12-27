#!/usr/bin/env bash
# Superfile: config/hotkeys parse, plugin flags, matugen theme template, the
# desktop entry, bat palette config, Hyprland main file-manager bind and the
# fish `spf`/`spff` wrappers.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SPF_DIR="$ROOT/modules/superfile/.config/superfile"
TPL="$ROOT/modules/matugen/.config/matugen/templates/superfile.theme.toml"
CONFIG_FISH="$ROOT/modules/fish/.config/fish/config.fish"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

for file in config.toml hotkeys.toml; do
    if [[ -r $SPF_DIR/$file ]]; then
        pass "superfile $file exists"
    else
        fail "superfile $file is missing"
    fi
done

if grep -qxF 'local fileManager = "kitty spf"' "$ROOT/modules/hypr/.config/hypr/hyprland.lua"; then
    pass "Hyprland launches kitty spf on the file-manager bind"
else
    fail "Hyprland fileManager does not launch kitty spf"
fi

DESKTOP="$ROOT/modules/superfile/.local/share/applications/superfile.desktop"
if grep -qxF 'Exec=kitty spf %f' "$DESKTOP" &&
    grep -qxF 'MimeType=inode/directory;' "$DESKTOP"; then
    pass "superfile desktop entry opens directories with kitty spf"
else
    fail "superfile desktop entry misses the directory handler"
fi

if grep -qxF -- '--theme=ansi' "$ROOT/modules/apps/.config/bat/config"; then
    pass "bat renders with the terminal ANSI palette"
else
    fail "bat config does not use the ANSI palette"
fi

if command -v python3 >/dev/null 2>&1 && python3 -c 'import tomllib' 2>/dev/null; then
    if python3 - "$SPF_DIR/config.toml" "$SPF_DIR/hotkeys.toml" <<'PY'
import sys, tomllib
config = tomllib.load(open(sys.argv[1], "rb"))
hotkeys = tomllib.load(open(sys.argv[2], "rb"))
assert config["theme"] == "matugen", config.get("theme")
assert config["cd_on_quit"] is True
assert config["metadata"] is True
assert config["enable_md5_checksum"] is True
assert config["zoxide_support"] is True
assert config["code_previewer"] == "bat"
assert config["transparent_background"] is True
assert config["editor"] == "micro"
assert config["dir_editor"] == "micro"
assert config["default_sort_type"] == 4
assert "N" in hotkeys["split_file_panel"], hotkeys.get("split_file_panel")
open_with = config["open_with"]
for ext in ("png", "jpg", "gif", "svg", "webp"):
    assert open_with.get(ext) == "imv", (ext, open_with.get(ext))
for ext in ("mp3", "flac", "mp4", "mkv", "webm"):
    assert open_with.get(ext) == "mpv", (ext, open_with.get(ext))
for ext in ("doc", "docx", "xlsx", "pptx"):
    assert open_with.get(ext) == "libreoffice", (ext, open_with.get(ext))
assert open_with.get("pdf") == "firefox"
for ext in ("zip", "7z", "tar"):
    assert open_with.get(ext) == "ark", (ext, open_with.get(ext))
PY
    then
        pass "superfile config and hotkeys parse with the expected flags"
    else
        fail "superfile config or hotkeys is invalid or misses flags"
    fi
else
    pass "python3 tomllib is not available; TOML parse checks skipped"
fi

if grep -qE '#[0-9A-Fa-f]{3,8}\b' "$TPL"; then
    fail "superfile theme template has a literal hex colour"
else
    pass "superfile theme template uses palette placeholders only"
fi

if grep -qE '\{\{[[:space:]]*colors\.[a-z_]+\.default\.hex[[:space:]]*\}\}' "$TPL"; then
    pass "superfile theme template references matugen colours"
else
    fail "superfile theme template has no matugen colour placeholders"
fi

if grep -qF "templates/superfile.theme.toml" "$ROOT/modules/matugen/.config/matugen/config.toml.in" &&
    grep -qF "'~/.config/superfile/theme/matugen.toml'" "$ROOT/modules/matugen/.config/matugen/config.toml.in"; then
    pass "matugen registry renders the superfile theme"
else
    fail "matugen registry misses the superfile theme output"
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
sed -E 's/\{\{[[:space:]]*colors\.[a-z0-9_]+\.default\.hex[[:space:]]*\}\}/#112233/g' "$TPL" >"$work/theme.toml"
if command -v python3 >/dev/null 2>&1 && python3 -c 'import tomllib' 2>/dev/null; then
    if python3 - "$work/theme.toml" <<'PY'
import sys, tomllib
theme = tomllib.load(open(sys.argv[1], "rb"))
assert theme["full_screen_bg"] == "#112233"
assert theme["file_panel_item_selected_bg"] == "#112233"
assert theme["full_screen_fg"] == "#112233"
PY
    then
        pass "rendered superfile theme is valid TOML with role mapping"
    else
        fail "rendered superfile theme does not parse or misses roles"
    fi
else
    pass "python3 tomllib is not available; rendered theme parse skipped"
fi

if ! command -v fish >/dev/null 2>&1; then
    pass "fish is not installed; spf wrapper checks skipped"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    ((FAIL == 0))
    exit
fi

fish_bin="$(command -v fish)"
mkdir -p "$work/home" "$work/xdg/fish" "$work/bin" "$work/start" "$work/target"
cp "$CONFIG_FISH" "$work/xdg/fish/config.fish"
cat >"$work/bin/uwsm" <<'STUB'
#!/bin/sh
exit 1
STUB
cat >"$work/bin/spf" <<'STUB'
#!/bin/sh
if [ "$1" = "path-list" ] && [ "$2" = "--lastdir-file" ]; then
    printf '%s\n' "$STUB_LASTDIR"
    exit 0
fi
printf '%s\n' "$*" >>"$STUB_ARGS"
target="$STUB_TARGET"
[ -n "$1" ] && target="$1"
printf "cd '%s'\n" "$target" >"$STUB_LASTDIR"
exit 0
STUB
cat >"$work/bin/fd" <<'STUB'
#!/bin/sh
printf '%s\n' "$STUB_DIR"
STUB
cat >"$work/bin/fzf" <<'STUB'
#!/bin/sh
cat >/dev/null
printf '%s\n' "$STUB_DIR"
STUB
chmod +x "$work/bin/uwsm" "$work/bin/spf" "$work/bin/fd" "$work/bin/fzf"

out="$(env -i HOME="$work/home" XDG_CONFIG_HOME="$work/xdg" \
    PATH="$work/bin:/usr/bin:/bin" TERM=dumb \
    STUB_LASTDIR="$work/lastdir" STUB_TARGET="$work/target" \
    STUB_ARGS="$work/spf-args" STUB_DIR="$work/target" \
    "$fish_bin" -i -c "builtin cd -- $work/start; spf; pwd" 2>/dev/null)"
if [[ $out == "$work/target" && ! -e $work/lastdir ]]; then
    pass "fish spf wrapper cds to the lastdir directory and removes the file"
else
    fail "fish spf wrapper did not cd to the target or left lastdir: $out"
fi

: >"$work/spf-args"
out="$(env -i HOME="$work/home" XDG_CONFIG_HOME="$work/xdg" \
    PATH="$work/bin:/usr/bin:/bin" TERM=dumb \
    STUB_LASTDIR="$work/lastdir" STUB_TARGET="$work/fallback" \
    STUB_ARGS="$work/spf-args" STUB_DIR="$work/target" \
    "$fish_bin" -i -c "builtin cd -- $work/start; spff; pwd" 2>/dev/null)"
if [[ $out == "$work/target" && ! -e $work/lastdir ]] &&
    grep -qxF "$work/target" "$work/spf-args"; then
    pass "fish spff picks a directory with fd/fzf and opens spf there"
else
    fail "fish spff did not open spf in the selected directory: $out / $(cat "$work/spf-args")"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
