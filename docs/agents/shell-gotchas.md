# Shell and test gotchas

Pitfalls hit in tests and shell scripts, plus the shellcheck fixes that keep
`make lint` green.

## Gotchas

- A stub reading stdin (`cat >>log`) blocks forever when the command under
  test runs from an interactive session without stdin redirect (the stub
  waits on the terminal; a non-interactive runner hides this via EOF). Guard
  the drain: `[ -t 0 ] || cat >>log`. Reproduce with an idle TTY: `mkfifo in;
  sleep 900 >in & script -qec 'bash tests/<name>.sh' /dev/null <in`.
- A picker-wrapper stub echoes the full selected row, markers included
  (`6 (current)`), like the real wrapper: the caller strips the marker, so a
  bare-value stub leaves that branch untested (task 113: review caught it,
  the suite did not).
- The `pick_icon` stub in `tests/control-center.sh` captures raw `"$@"`:
  prompt line first, then `icon|label` specs. Match a label after the pipe
  (`'\|(Enable|Disable) idle'`): a `^` anchor never matches an icon-prefixed
  row, so a negative check with one passes vacuously (task 181).
- `grep -q` in a pipeline fails with exit 141 (SIGPIPE) under
  `set -o pipefail`; capture output into a variable first.
- A redirect inside `$(<file 2>/dev/null)` silently yields empty even when
  the file exists: bash reads the file directly only for exact `$(<file)`.
  Use `$(cat file 2>/dev/null)` when a redirect is needed; `tests/style.sh`
  bans the pattern.
- `grep -r --exclude-dir=docs` matches the basename at any depth, also
  skipping a shipped `modules/<name>/.../docs/` subtree: exclude a top-level
  directory by full path (`grep -v "^$ROOT/docs/"`).
- `env -i PATH=...` strips bash from `PATH`, so the shebang fails
  (`env: 'bash': No such file or directory`). To test a "command missing"
  guard, build a directory containing only a bash symlink.
- "Command missing" assertions need an explicit `PATH`: the host's
  `~/.local/bin/dill-do-ts` is on the PATH and provides repo module scripts,
  masking the dead reference. Use an explicit `PATH` (`tests/firewall.sh`,
  `tests/gamemode.sh`).
- Associative-array subscript with spaces: literal
  `${arr[Odd "Quote" Mouse]}` loses quotes at expansion and looks up the
  wrong key. Quote the subscript or pass `${arr[$key]}`.
- The write tool drops a new file's final newline. `tests/style.sh` checks
  every text file, tracked and untracked; still confirm the last byte after
  writing: `tail -c1 <file> | od -c`.
- `install.sh` resets `DRY_RUN`, `ASSUME_YES`, and `VERBOSE` to 0 when
  sourced, silently losing env overrides. Set them after `source`
  (`ASSUME_YES_AFTER` pattern in `tests/system-files.sh`).

## shellcheck

`shellcheck -x tests/<name>.sh` is faster than full `make lint` while
iterating on one file.

- Above `source "$var"`, add `# shellcheck source=/dev/null`; if a similarly
  named local triggers SC2153, disable it on that line.
- A stub's single quotes keep `$vars` for run-time expansion, so SC2016 fires
  on the writer: disable above the `printf` with the reason
  (`tests/doctor-managed.sh`).
- SC2034 flags state variables only a sourced script reads. Build them as one
  `export` line (`tests/services.sh`); arrays cannot be exported, so give
  each `declare` its own `# shellcheck disable=SC2034 # reason`.
- SC2319 fires on `$?` appearing a second time in one condition chain
  (`[ $? -gt 0 ] && exit $?` reads the `[` status, always 0). Capture
  `rc=$?` once after the command and test `$rc` (`expect $?` pattern in
  `tests/diag-output.sh`).
