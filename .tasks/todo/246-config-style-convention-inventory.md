# Define config style convention and inventory all configs

Write one concrete convention for hand-written config sources (title line,
comment style, section headers, option grouping, blank lines, naming, when
to split, sub-config folder placement) and produce an inventory that marks
every config file: leave, regroup sections, split, move, or consolidate.

- [ ] Inventory every file under `modules/*/.config/` and `system/`, marking
      hand-written vs vendored/app-managed/generated (shot: path, lines,
      owner module, verdict).
- [ ] Decide the convention with the user: section header/divider form,
      order of sections, blank-line spacing, sub-config folder pattern,
      split threshold, and consolidation rule for awkwardly split files.
      Record it in a tracked docs page and cite it from the relevant AGENTS
      pointer (writing-for-agents skill).
- [ ] Decide whether matugen `templates/` are grouped in sub-folders and
      what that means for `matugen/config.toml.in` output paths.
- [ ] Add mechanical checks for the testable parts of the convention to
      `tests/style.sh` (title line, section header/divider shape, line
      budget, max file size) with fixture tests and a mutation check.
- [ ] Note every area ticket (247-251) affected by the inventory.

Notes: depends on nothing; blocks 247-251. Spec is 245. Existing splits to
       respect: 100 (hypr Lua loader + look-and-feel), 101 (kitty trimmed,
       other oversized left with reasons), 151-154 (hypr splits in
       unverified). Visual style is out of scope: DESIGN.md / 222-229.
       "Consolidate" means merge or place beside siblings configs split
       where splitting is not warranted; confirm the reading with the user
       during the interview.
