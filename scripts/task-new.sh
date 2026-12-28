#!/usr/bin/env bash
# Create a new task file in .tasks/todo/ with the next free NNN id.
#
# Usage:
#   task-new.sh <slug> --title <t> [--body <text>] [--root <dir>]
#
# The id is one higher than the largest NNN across every .tasks/*/*.md at
# call time (parallel sessions create tasks, so a previous listing can be
# stale). Refuses when the slug is invalid, the title is empty, or a task
# with the same "# <title>" already exists in any status folder. Prints the
# relative path of the created file. --root points at a directory holding
# .tasks/ (test suite).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TASKS="$ROOT/.tasks"

slug=""
title=""
body=""

die() { printf 'task-new: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
Usage: task-new.sh <slug> --title <t> [--body <text>] [--root <dir>]

Creates .tasks/todo/NNN-<slug>.md with NNN one higher than the largest
existing task id across every status folder. Refuses a duplicate title.
EOF
    exit 2
}

while (($#)); do
    case $1 in
        --title) [[ $# -ge 2 ]] || usage; title="$2"; shift 2 ;;
        --body) [[ $# -ge 2 ]] || usage; body="$2"; shift 2 ;;
        --root) [[ $# -ge 2 ]] || usage; ROOT="$2"; TASKS="$ROOT/.tasks"; shift 2 ;;
        -h|--help) usage ;;
        -*) die "unknown option: $1" ;;
        *)
            [[ -z $slug ]] || die "unexpected argument: $1"
            slug="$1"
            shift
            ;;
    esac
done

slug="${slug%.md}"
[[ -n $slug ]] || usage
[[ $slug =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] \
    || die "invalid slug '$slug' (lowercase letters, digits, hyphens)"
[[ -n $title ]] || die "--title is required"

# Duplicate titles break task-move.sh (it refuses ambiguous matches).
for f in "$TASKS"/*/*.md; do
    [[ -f $f ]] || continue
    if [[ "$(head -n1 "$f")" == "# $title" ]]; then
        die "a task with title \"$title\" already exists: ${f#"$ROOT"/}"
    fi
done

next_id() {
    local max=0 f base n
    for f in "$TASKS"/*/*.md; do
        [[ -f $f ]] || continue
        base="$(basename "$f")"
        [[ $base =~ ^([0-9]+)- ]] || continue
        n=$((10#${BASH_REMATCH[1]}))
        ((n > max)) && max=$n
    done
    printf '%03d' $((max + 1))
}

mkdir -p "$TASKS/todo" || die "cannot create $TASKS/todo"
while :; do
    id="$(next_id)"
    dest="$TASKS/todo/$id-$slug.md"
    # noclobber makes the create fail if another call took the same id
    # between next_id and here; then recompute and retry.
    if (set -C; printf '# %s\n' "$title" >"$dest") 2>/dev/null; then
        break
    fi
    sleep 0.1
done

if [[ -n $body ]]; then
    printf '\n%s\n' "$body" >>"$dest"
fi

printf '%s\n' "${dest#"$ROOT"/}"
