#!/usr/bin/env bash
# The CI container must install every external tool its workflow steps call.
# A missing make in the pacman line kept every push red before the badge
# exposed it; this test guards the workflow's tool list and run steps.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf 'PASS %s\n' "$*"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$*"; }

workflow="$ROOT/.github/workflows/ci.yml"
if [[ ! -r $workflow ]]; then
    fail "CI workflow exists at .github/workflows/ci.yml"
    printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
    exit 1
fi

pacman_line="$(grep -E '^[[:space:]]*run:[[:space:]]*pacman[[:space:]]' "$workflow" | head -n1 || true)"
if [[ -n $pacman_line ]]; then
    pass "CI workflow installs packages with pacman"
else
    fail "CI workflow installs packages with pacman"
fi

installed=()
if [[ $pacman_line == *" --needed "* ]]; then
    read -r -a installed <<<"${pacman_line#*--needed }"
fi

has_pkg() {
    local pkg="$1" item
    for item in "${installed[@]}"; do
        [[ $item == "$pkg" ]] && return 0
    done
    return 1
}

# make lint and tests/run.sh only stay healthy with these tools present.
for tool in bash make shellcheck jq git; do
    if has_pkg "$tool"; then
        pass "CI installs $tool"
    else
        fail "CI installs $tool (missing from the pacman line)"
    fi
done

mapfile -t run_lines < <(sed -n 's/^[[:space:]]*run:[[:space:]]*//p' "$workflow")
if ((${#run_lines[@]})); then
    pass "CI workflow has run steps"
else
    fail "CI workflow has run steps"
fi

for line in "${run_lines[@]}"; do
    stage="${line%%&&*}"
    stage="${stage%%||*}"
    stage="${stage%%;*}"
    read -r first _ <<<"$stage" || true
    [[ -n ${first:-} ]] || continue
    case "$first" in
        ./*)
            path="${first#./}"
            if [[ -e $ROOT/$path ]]; then
                pass "CI run step script exists: $path"
            else
                fail "CI run step script exists: $path"
            fi
            ;;
        pacman)
            pass "CI run step uses the container's pacman"
            ;;
        *)
            if has_pkg "$first"; then
                pass "CI run step tool is installed: $first"
            else
                fail "CI run step calls $first but the pacman line does not install it"
            fi
            ;;
    esac
done

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$PASS" "$FAIL"
((FAIL == 0))
