# Task files

One file per task under `.tasks/` (tracked — the history is part of the
repository):

- `.tasks/<status>/NNN-slug.md` — the task; the status folder is its state.
- A feature spec covering several tasks lives as
  `.tasks/todo/NNN-<slug>-spec.md`; move it with the last ticket or it stays
  orphaned in `todo/`.
- `.tasks/logs/` — per-task autonomous run logs; git-ignored, they quote
  live-machine output.

Status folders:

- `todo/`: waiting to start; the first file alphabetically is current.
- `doing/`: being worked on; at most one file.
- `unverified/`: committed, waiting for the user's live check.
- `blocked/`: waiting for an answer or decision; `notes:` says what.
- `done/`: verified live by the user.

A task whose changes live only in git-ignored files still moves to
`unverified/`: nothing is committed, so its meta carries `commit: none` and
`files: none`, and `check:` says what to verify on disk; close as `done` with
`commit: none`.

The `NNN` id is unique across all folders; the file name never changes after
creation so logs and references keep pointing at the same task.

Task files are the only task state; a commit records work, not verification.
Before creating a task for a found problem, search every `.tasks/` status
folder for coverage; extend an existing task via `task-move.sh --notes`
instead of duplicating.

Search `.tasks/` with `ls`, `find`, or grep — the glob tool skips dot
directories unless `hidden:true`, so an empty glob result proves nothing.
Only `.tasks/logs/` is ignored and needs explicit grep. A subagent brief that
searches the task tree says which it means.

## File format

Line 1 is a `# <title>` heading. The body carries the description and
subtasks (one file or behavior each); tick each (`- [x]`) as it lands because
a later session reads unticked items as open work. Claims about repo state or
history in the body cite the file or commit checked, or read as a step to
verify. Mirror existing tickets: read one from `.tasks/todo/` before writing
a new one.

After the body, a meta block records the task history:

```
# <Task title>
<One-sentence description.>

- [ ] <subtask>
- [ ] <subtask>

---
date: <YYYY-MM-DD>
commit: `<short hash>`
files: `<paths>`
check: <what the user verifies live>
done: <one sentence>
notes: <what the next agent must know>
```

Meta rules:

- Separate the block with `---`; each key is `key: value`.
- Multiline values continue on indented lines (two spaces). `check:` may be a
  numbered list of indented items. Blank lines belong to the value above:
  a value runs from its `key:` line to the next key line, and `task-move.sh`
  re-emits it as-is on every move.
- Every `check:` item applies on the host where the task is verified live (no
  battery or lid checks on a lid-less desktop, etc.) and is proven to apply
  the change; an alternative enters a check only after being seen working.
- Key order: `date`, `commit`, `files`, `check`, `done`, `notes`.
- `date` is the last move or meta update; `task-move.sh` updates it every run.
- The meta block is the file's last block, from `---` to EOF; trailing text
  breaks `scripts/check-task-files.sh`. Append via `task-move.sh`, never by
  hand.
- `unverified` carries `date`, `commit`, `files`, `check`; `done` adds
  `done`. `todo/`, `doing/`, and `blocked/` may have no meta block.

## Moving a task

`scripts/task-move.sh` finds the file by exact `# <title>`, moves it into the
status folder, and updates its meta. A same-folder call updates meta in place;
untouched keys stay. It refuses unchanged when the title matches zero or
multiple files:

```
scripts/task-move.sh <status> --title <t> [--commit <hash>] [--files <paths>]
                     [--check <text>] [--summary <text>] [--notes <text>]
```

Commit a move with both sides staged (`git add -A .tasks/`): the old
deletion is unstaged by default, and a rename split across two commits loses
the rename in each commit.

Move a task when:

- committing its work: `unverified`, with `--commit`, `--files`, `--check`;
- the user confirms it live: `done`, with `--commit`, `--files`, `--summary`;
- it waits for a decision: `blocked`, with `--notes` saying what it waits for.

`--notes` works for every move except `done`, appending indented continuation
lines to existing `notes:`; `--check` is only for `unverified`; `--summary`
only for `done`. To append without moving, pass its current folder as
`<status>`. Required args still apply in place: `unverified` needs
`--commit`, `--files`, `--check`, and `--check` replaces the stored value.

## What to leave for the next agent

The next agent will not remember your mistakes or decisions.

- About the code (why, a gotcha, a non-obvious reason): a comment next to the
  code.
- About a code location (function, call site, pattern): a function name or
  grep anchor, not a line number — numbers drift between tasks.
- About the task or process (decision, failed approach, open question): the
  task's `notes:`. Append one short line each time you learn something a
  later step needs; files survive compaction, memory does not.
