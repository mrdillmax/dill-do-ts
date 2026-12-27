# Installer TUI styling

The installer menu reads as part of the desktop: marker-prefixed section
headers, one bordered summary box, symbol-plus-word status rows, ANSI 16
colours that survive NO_COLOR and degrade cleanly through whiptail, dialog
and plain bash.

**Rewrite required (2026-12-28):** ADR 0013 supersedes ADR 0012 — the
marker is dead, selection uses the primary fill, the bar islands are
translucent. This ticket references the old DESIGN.md; rewrite it before
starting.

Blocked by: 223 (design token checker).

- [ ] lib/tui.sh: section headers render as `▌ Title` (marker blue, title
  bold, no box); marker falls back to `|` when the locale is not UTF-8 or
  TERM=linux; colour suppressed when NO_COLOR is set or output is not a TTY.
- [ ] gum borders point at blue (4) instead of cyan (6).
- [ ] Status rows: symbol plus word from the DESIGN.md section 8 table (ok /
  warn / error / run) with ASCII fallbacks; colour never the only signal.
- [ ] whiptail and dialog paths receive plain strings with no ANSI escapes;
  titles, order and wording match the gum path.
- [ ] One `--border normal` box for the final summary, padding `0 2`.
- [ ] Copy pass on menu_items_for/menu_title_for touched rows: sentence
  case, one name per action from menu to result, errors say what failed and
  what to do.
- [ ] Existing menu tests green (./tests/run.sh menu install-dry-run
  verbose); mutation check recorded in notes; make lint green.

Facts:
- lib/tui.sh verified 2026-12-27: gum -> whiptail -> dialog -> plain bash
  ladder, gum style --border normal --border-foreground 6 today.
- lib/common.sh carries ANSI constants (reset/dim/bold/red/green/yellow/blue).
- DESIGN.md section 8 Installer TUI carries the rule set.
