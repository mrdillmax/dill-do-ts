#!/usr/bin/env bash
# Convenience wrapper: run the mouse tuner from a checkout of this repository.
# After installation the same tool is available as ~/.local/bin/dill-do-ts/mouse-tune.sh.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DILL_DO_TS_DIR="$repo" exec "$repo/modules/mouse-sensitivity/.local/bin/dill-do-ts/mouse-tune.sh" "$@"
