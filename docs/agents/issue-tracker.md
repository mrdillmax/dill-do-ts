# Issue tracker: Local Markdown

Tasks and tickets live in `.tasks/<status>/NNN-slug.md`. Follow
`docs/agents/task-files.md` for file format and `scripts/task-move.sh` moves.

Design artifacts live elsewhere: resolved terms in `GLOSSARY.md` and
approved decisions as ADRs under `docs/adr/` (see `docs/agents/domain.md`),
not in `.tasks/`.

- **Publish to the issue tracker**: create `.tasks/todo/NNN-slug.md` with
  `scripts/task-new.sh <slug> --title <t>` — it picks the next free `NNN`
  across `.tasks/*/*.md` at call time (parallel sessions create tasks, so a
  previously listed max id can be stale) and writes the `# <title>` heading.
- **Fetch the relevant ticket**: grep for the title across
  `.tasks/*/*.md` and read the matching file.
- **Stay local**: no `gh`, no labels, no PRs.
