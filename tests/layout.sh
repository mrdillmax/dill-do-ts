#!/usr/bin/env bash
# Repository layout: executables belong in ~/.local/bin/dill-do-ts,
# declarative files in ~/.config.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

while IFS= read -r file; do
    if [[ -x $file ]]; then
        fail "executable in .config: ${file#"$ROOT"/}"
    fi
done < <(find "$ROOT/modules" -path '*/.config/*' -type f)

for name in powermenu.sh dunst-history.sh; do
    found=0
    for candidate in "$ROOT"/modules/*/.local/bin/dill-do-ts/"$name"; do
        [[ -x $candidate ]] && found=1
    done
    if ((found)); then
        pass "$name lives in .local/bin/dill-do-ts"
    else
        fail "$name is not in .local/bin/dill-do-ts"
    fi
done

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
