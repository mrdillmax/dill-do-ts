# Document the file override layer and promotion path

Docs cover the layer, how to promote a tuned file back, and the known limitation.

Blocked by: 216-219 (all surfaces landed).

- [ ] User-facing docs (docs/system.md): the overrides layer, deleting an override restores repo tracking (effective at the next publish), the upstream-drift warning from the stored base hash.
- [ ] Promotion path: the exact cp command from override to hosts/<host>/<file>, commit, then delete the override and republish.
- [ ] Known limitation recorded: manual edits to other stow-linked module files are not covered by the override layer.
- [ ] Uninstall behavior documented as verified in the behavior tickets: overrides are not managed rows and are preserved; published regular-file targets are unaffected.
- [ ] make lint green; the doc paths cited in the task notes.

Facts:
- User decision 2026-12-27 (Q11): document the promotion path; do not extend sync.sh pull to hosts/.
- Consultation notes (relayed 2026-12-27): deleting the override is the escape hatch; it takes effect at the next publish.
- External review (relayed 2026-12-27): the uninstall check is behavior, verified in 216 and the surfaces; here it is only documented.
