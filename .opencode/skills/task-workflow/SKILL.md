---
name: task-workflow
description: Work a repo task from `.tasks/` or a user task command ("наступна задача", "що перевірити", "перевірив все ок", "перевірено: <name>", "додай задачу: <text>").
---

Each task runs in a fresh session (`/clear` between tasks); all state lives in `.tasks/`.

- **Skill pipeline** (before step 1, for tasks that need design alignment): ask the user to invoke the user-only skills in order — `@grill-with-docs`, `@to-spec`, `@to-tickets`; the agent never invokes them itself (`disable-model-invocation: true`), so naming them and waiting is the mechanism. Where artifacts land: resolved terms into `GLOSSARY.md`, approved decisions (the spec's "why") into an ADR under `docs/adr/` (docs/agents/domain.md), tickets into `.tasks/todo/` (docs/agents/issue-tracker.md); the skills' own defaults (`.scratch/`, triage labels, gh) never apply — `ready-for-agent` rides as a body `Status:` line. Skip for one-line fixes.
- **Reading rule**: read the active task file; inspect `unverified/` and `done/` with `grep -n` or `tail`. Orient with excerpts; read whole only files you will edit. Inside a subtask, read edited files whole, use `grep` only to locate targets, and skip unrelated files.
- **Persistence rule**: append decisions, findings, facts, dead ends, and test baseline (green vs pre-existing failures) to the task's `notes:` through `scripts/task-move.sh` (`--notes` appends; never hand-edit the meta block) the moment you find them, read them back instead of re-deriving them, and store drafts in the git-ignored `personal/` directory (create it if absent) instead of `/tmp`. A batch written only at the end is lost to crashes and timeouts.
- **Triage rule**: treat a pasted error as a symptom, not a diagnosis — reproduce it (a Digest subagent when the output is long) and find the failing mechanism before editing code.

User commands (Ukrainian):

- **"наступна задача"** (or a named task): run steps 1–8 below.
- **"що перевірити"** / **"наступна перевірка"**: show only the first file in
  `.tasks/unverified/` — its title and 2–4 short bullets from `check:` in the
  form what / where / how. Nothing else. A task with `commit: none` is
  docs-only (no live check): say so.
- **"перевірив все ок"**: move the shown task to `done/` with
  `scripts/task-move.sh --summary ...`, commit the move, and in the same
  message show the next verification task's bullets. When the next task has a
  known live failure tracked by a `todo/` fix, say so and point to the fix
  instead of presenting its check as ready.
- **"ок"** over a docs-only list: move all listed `commit: none` tasks to
  `done/` in one batch commit.
- **"перевірено: <name>"**: move the task to `done/` with `scripts/task-move.sh`.
- **"додай задачу: <text>"**: rewrite vague text into one concrete goal, show it, and add it to `.tasks/todo/` with `scripts/task-new.sh <slug> --title <t>` (it allocates the next free NNN across all status folders). The task text steers an agent, not a human: phrase it with `docs/agents/harness.md` and `writing-for-agents`. Split repo-wide or multi-area work (>1 session / ~3–5 files) into ordered task files in `.tasks/todo/` with dependencies in `notes:`.

Run steps 1–8 without stopping except for interview questions, plan approval, and real blockers (block waiting tasks via `scripts/task-move.sh blocked --title <t> --notes <what it waits for>`, and never start a second task). Skills named in the steps are optional helpers: if one is unavailable, do the step directly; root `AGENTS.md` wins on any conflict.

1. Create the task's worktree from `master` (root `AGENTS.md` "Worktrees"). Inside it take the named task or the first file in `.tasks/todo/`; move it to `doing/` with `scripts/task-move.sh doing --title <t> --notes 'worktree: <path>; branch: <branch>'`, commit the move, and fast-forward `master` so the main checkout sees the task.
2. **Interview** until scope and acceptance criteria are clear (`@grill-with-docs`): explore the repo through Find subagents first, then ask only what the repo cannot answer; record answers in `notes:`.
3. **Plan** (`@to-spec`; multi-area work: `@to-tickets`): write subtasks in the task file (one file or behavior each). If scope outgrows one session, move remaining parts into new task files in `.tasks/todo/` and keep only the first focused slice here. Wait for design confirmation before editing anything except `notes:`, and create no separate plan/design files in the repo.
4. Implement (`@implement`), test-first where testing conventions apply. Commit checkpoints on the task branch after each verified subtask so a crash or power loss loses at most one step. Fixes you discover but the task did not ask for: record them in the task's `notes:` and, when they are actionable work, add a `.tasks/todo/` task file; the diff ships what the task asked for.
5. Run the checks required by root `AGENTS.md` ("Testing").
6. Review (`code-review`), fix findings, then commit (review/commit gate in root `AGENTS.md`) and squash temporary checkpoint commits. If a review subagent never reports, review inline against the same criteria and record that in `notes:`.
7. Move to `unverified/` (`docs/agents/task-files.md`): `scripts/task-move.sh unverified --title <t> --commit <hash> --files <paths> --check <text>`.
8. Fast-forward `master` to the task branch in the main checkout, remove the task worktree (`git worktree remove <path>`), then report the changed files, checks run, and what the user must verify live after `./install.sh`. For visual outcomes attach the captured shot or name the capture gap per the `ui-visual-check` skill.
