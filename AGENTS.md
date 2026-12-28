Personal Arch Linux + Hyprland dill-do-ts; the installer links and renders
repo files into `$HOME`.

- Modules or packages (`modules/`, `packages/catalog.tsv`): read
  `modules/AGENTS.md`.
- Task files (`.tasks/`): read `docs/agents/task-files.md` first (or
  `docs/agents/issue-tracker.md` when a skill mentions tickets or an issue
  tracker).
- Domain vocabulary or ADRs (`GLOSSARY.md`, `docs/adr/`): read
  `docs/agents/domain.md`.
- Agent instructions or harness (writing `AGENTS.md` files, skills,
  hooks, tooling, subagent judgment): read `docs/agents/harness.md`.
- Tests (`tests/`, stubs, conventions): read `tests/AGENTS.md`.
- Repo docs (`docs/`): read `docs/AGENTS.md`.
- Releases, version tags, or release notes: read `docs/authoring.md`
  (Releases).

## Language

Write code, comments, commits, plans, task files, and subagent briefs and
reports in English. Reply in Ukrainian when the user writes Ukrainian; task
final reports and blocked questions in Ukrainian.

## Focus

Work one task at a time; keep each thought to one question, one decision,
and the immediate next tool call (or small batch). Wait for tool output
before planning later steps or drafting file contents.

When starting a task, first write 2–3 short Ukrainian sentences saying what
the task is about and what it changes. Before starting a subtask (not per
individual command), output one brief Ukrainian line (5–8 words) in the same
turn as your tool call saying what you are doing, and keep going. Speak
longer only for interview/plan pauses, blockers, or the final report.

## Worktrees

Run each task or standalone request in its own git worktree on persistent
disk (never `/tmp`), created from `master`, so no two tasks share
uncommitted changes:

    git worktree add -b task/<slug> ../dill-do-ts-<slug> master

For a `.tasks/` task, move it to `doing/`, append the worktree path and
branch to `notes:`, commit that move, and fast-forward `master` to it
before starting work, so a fresh session sees the task and where to
resume. Commit checkpoints on the task branch after each verified subtask;
squash temporary checkpoint commits before fast-forwarding `master` so the
final history passes `make check`. If `master` moved while the task ran,
rebase the task branch onto current `master` and re-run the checks before
fast-forwarding. Then remove the worktree (`git worktree remove <path>`). If a session starts with a task in
`doing/`, resume its recorded worktree (`git worktree list`) instead of
starting a second task. Leave the stable live clone (`~/dill-do-ts`) and
its links out of this loop.

## Subagents

The main agent keeps decisions, the task file, and commits. A subagent
starts with a clean context, does one bounded job, and returns a short
report, so raw output stays out of the main agent's window. Delegate by
default once a job needs more than three tool calls or its raw output
would pass ~50 lines; a single grep or file read stays inline.

- **Find**: where a symbol, option, or pattern is used; touched files;
  repo-wide sweeps.
- **Verify**: a tool option, output format, or comment claim against the
  man page, source, docs, or `docs/agents/tool-docs/`.
- **Digest**: a large file, log, or lint/test run, reporting the failing
  lines and the cause.
- **Fix**: an isolated one-file or one-behavior change; the main agent
  reads the diff.
- **Check**: mutation checks, `code-review`.

Brief the subagent with the question or spec, the paths in scope, and the
return format (default: one `path:line` plus a one-line finding per hit,
at most 20 lines). A brief is read-only unless it names the files the
subagent may edit.

Open the cited `path:line` before building on a report. Only the main
agent runs `scripts/task-move.sh`, appends `notes:`, and commits; record a
report's finding in `notes:` when a later step needs it.

## Hard rules

1. Run `install.sh` only with `--dry-run`. Apply `/etc` files through the
   `lib/` functions or scripts directly, one file at a time, after showing a
   diff and getting user confirmation.
2. Commit templates and `$HOME`-relative paths only — keep generated output
   (matugen colors, rendered configs), `/home/<user>` paths, and disk UUIDs
   out of commits.
3. Keep tests genuine: investigate failures rather than weakening or
   faking checks. Every new or changed test must be proven by a mutation
   check (red on the target break, green after restore) and recorded in
   `notes:`.
4. `personal/` is git-ignored private data: never stage it. The agent docs
   (`AGENTS.md` files, `docs/agents/`, `.opencode/skills/`) and the task
   files (`.tasks/`) are tracked and ship in a commit, so a citation inside
   them must resolve in a fresh clone — no path that only exists on this
   machine.
5. Tests and probes never touch the live `$HOME` configs, `/etc`, or the
   live Wayland session; use temp trees and private compositors. Edit repo
   files, not live copies or Stow symlink targets.
6. Installer changes keep the snapshot safety model: `--dry-run` changes
   nothing; every mutating run journals each path in `manifest.tsv` before
   touching it (the first row per path wins); restore undoes snapshots
   newest-first; every applied `/etc` file is validated and restored on
   failure.

## Testing

- Every change: run `make lint` and the matching test
  (`./tests/run.sh <pattern>`).
- Empty-diff audit tasks: `make lint` still runs; the full suite is
  optional as a baseline for `notes:`.
- Multi-area changes before commit: run `make check`.

## Task workflow

If no task file is active in `.tasks/doing/` and no task command was
given, execute the request directly. For an active task or a `.tasks/`
command (`наступна задача`, `перевірено: <name>`, `додай задачу: <text>`),
read `.opencode/skills/task-workflow/SKILL.md` before acting. Commit task
work only after `code-review` — even if a skill says to commit — and an
empty diff is verified against its sources and recorded in `notes:`.

## Agent skills

- Before a plan or design choice that is not a single-line edit, naming, or
  repo-answered choice, read
  `.opencode/skills/consult-external-model/SKILL.md`.
- Before writing or parsing options of an external tool (Hyprland, systemd,
  playerctl, dunst) or answering Arch setup/driver questions (e.g. for
  `docs/arch-install.md`), read
  `.opencode/skills/verify-external-options/SKILL.md`.
- Before changing or reporting rendered UI (waybar, rofi, hyprlock,
  control-center, dunst/OSD, kitty, theme), read
  `.opencode/skills/ui-visual-check/SKILL.md`.
- Before changing `install.sh`, `lib/snapshot.sh`, `lib/system.sh`,
  `hooks/pre-commit`, `scripts/audit.sh`, or any installer/stow/snapshot/
  restore/override/`/etc` file, read
  `.opencode/skills/installer-safety/SKILL.md`.
- When copying or updating third-party code in a module, read
  `.opencode/skills/vendor-third-party-code/SKILL.md`.
- Before claiming a new or changed test under `tests/` catches its target
  regression, read `.opencode/skills/mutation-check/SKILL.md`.
- Before running or diagnosing `tests/hypr-headless.sh` /
  `tests/gamescope-render.sh`, or after a Hyprland config change that needs a
  render check, read `.opencode/skills/compositor-tests/SKILL.md`.
- Interview: `grilling`; coding discipline: `karpathy-guidelines`.
- Bug fix or new module: `tdd`; unexplained failure: `diagnosing-bugs`.
- UI / visual / UX beyond the repo's tokens: `ui-ux-pro-max` (existing style
  wins).
- Pre-commit review: `code-review` (Spec = task file in `.tasks/doing/`).
- Writing task files, specs, tickets, or editing `AGENTS.md` / pointer docs:
  `writing-for-agents`.
- Docs / README text: `technical-documentation`, then `stop-slop`.

## Style

Match the existing visual style (theme, matugen templates, colors, fonts,
icons, spacing, layout) and code style (shell conventions, naming, file
layout). Read a similar existing module or script before writing; ask
before deviating. Shipped comments state rules inline and cite tracked paths,
not scratch files. Confirm factual claims in comments against a source you
read; search snippets are leads. After removing or renaming an option, grep
the old name so no reference survives.
