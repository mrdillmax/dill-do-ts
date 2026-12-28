#!/usr/bin/env bash
# matugen post_hook for Spotify: re-apply the generated palette without
# restarting Spotify, and turn a failure into an actionable warning (matugen
# ignores non-zero hook exits, so its own error would scroll past).
set -uo pipefail

if ! command -v spicetify >/dev/null 2>&1; then
    printf 'warning: spicetify is not installed; Spotify colours were not applied\n' >&2
    exit 0
fi

if spicetify apply -n; then
    exit 0
fi

printf '%s\n' \
    'warning: spicetify apply failed; Spotify colours were not applied.' \
    'If Spotify was reinstalled or updated, run: spicetify backup apply' >&2
exit 0
