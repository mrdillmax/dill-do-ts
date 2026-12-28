# Final sweep: enforce config layout convention repo-wide

After 247-250 land, verify every row of the 246 inventory is resolved, turn
the remaining testable convention rules into enforced checks, and close the
spec 245.

- [ ] Re-run the inventory and confirm every file is either conformant or
      explicitly excluded (vendored/app-managed/generated) with a reason.
- [ ] Extend `tests/style.sh` (or sibling test) to cover missing mechanical
      rules from 246; mutation check each new check and record it in notes.
- [ ] Grep for old paths left by moves across scripts, tests, docs,
      control-center links, and AGENTS pointers.
- [ ] `make lint`, `./tests/run.sh` green; `make check` if multi-area diffs
      touch scripts/tests broadly.
- [ ] Move spec 245 with this ticket.

Notes: blocked by 247-250 and 246. Spec 245.
