# Agents

Rules for working with coding agents: running a task and writing the
`AGENTS.md` files that steer them. The task-to-skill mapping lives in the root
`AGENTS.md` ("Agent skills"); this doc explains the judgment behind it. For
document-writing technique — pointer wording, phrasing, pruning — use the
`writing-for-agents` skill.

## Working with agents

- Keep a shared language: name domain terms and decisions through
  `docs/agents/domain.md`, so names stay consistent and conversations stay
  short.
- Run work as a pipeline, not one prompt: align, spec, implement, review,
  verify — each stage with a boundary check. This repo's pipeline is the
  `task-workflow` skill (task-file format: `docs/agents/task-files.md`).
- Demand content evidence for duplication claims: an inventory cluster counts
  as duplication only when 2–3 identical consecutive lines appear on both
  sides. Identical function or option names with different bodies are a name
  match — verify bodies before designing a shared helper.
- The main agent owns the task and commits; subagents take context-heavy side
  work and return a short report, so raw output stays out of the main window.
  The operative rule: root `AGENTS.md` ("Subagents").
- Keep the harness minimal: add a tool, skill, or hook only after measuring
  that the agent fails without it. Hooks earn their place at lifecycle
  boundaries (session end), not after every action. Standard search (grep,
  glob, reading files) beats RAG and vector indexes at this repo size.
- Watch for sediment: every harness component assumes the model cannot do
  something alone, and models improve. Re-check old assumptions on a model
  generation change; a component that no longer changes behavior is dead
  weight — remove it.

## Writing AGENTS files

An `AGENTS.md` is the entry point into a project: enough to start work and
pointers to the details.

- Reference a skill for repeated work instead of copying its procedure into
  the file; the root only needs to say when to reach for it.
- Repo-local skills live in `.opencode/skills/<name>/SKILL.md`. Move a
  rarely-used procedure from an always-loaded `AGENTS.md` into a local skill
  and leave a short trigger pointer.
- Personal preferences (answer language, editor habits) belong in the agent's
  user instructions; this repo keeps the shared Language and Focus rules in
  the root `AGENTS.md` so they travel with the checkout.
