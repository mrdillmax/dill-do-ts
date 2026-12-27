# Design token checker and shared tokens

The design system gets teeth before any component moves: a checker script
fails on the forbidden values of DESIGN.md section 10, a test proves its
verdicts, and an explicit exempt list keeps the suite green until each
component ticket removes its own lines.

Blocked by: none (first ticket of the feature).

- [x] scripts/check-design.sh discovers `*.css` and `*.rasi` under modules/
  and hosts/ automatically (a new shared theme file like ticket 225's is
  scanned without touching the script) and excludes third-party styles
  (modules/apps: firefox, spicetify) and the matugen templates directory —
  the colour source, out of scope; its three non-CSS render targets
  (dunstrc, hyprlock.conf, kitty.conf) are scanned explicitly via
  NON_CSS_TEMPLATES with the format-neutral rules.
- [x] Fails on: hex/rgb(/rgba( literals, font-weight >= 700, `transition:
  all` or duration > 200ms, spacing outside 0/4/8/12/16/24, radius outside
  0/8/12, box-shadow without inset, linear-gradient.
- [x] EXEMPT is an explicit path list at the top of the script (never
  derived from the discovered set), one line per file, with the removing
  ticket named in a comment; stale entries (file gone) fail loudly.
- [x] Duration regex accepts a leading dot: `([0-9]*\.)?[0-9]+m?s`, so
  `.15s` is 150ms and not 15s; fixture for `.15s` stays green and `1.5s`
  fails.
- [x] Non-CSS templates (dunstrc, hyprlock.conf, kitty.conf): the checker
  enforces only the format-neutral rules (colour literals, weight, gradient,
  shadow); spacing/radius stay manual per DESIGN.md section 10 — the script
  header and DESIGN.md say so, no false confidence.
- [x] tests/design-tokens.sh per tests/AGENTS.md: fixture files with one
  violation each produce the expected FAIL line, clean fixtures (including
  `.15s`) stay green, the repo scan is green with the current exempt list;
  mutation check recorded in notes.
- [x] `make lint` stays green.
- [x] Verify the matugen roles DESIGN.md section 3 needs actually render:
  waybar template loop covers surface_container_high/highest (confirmed
  2026-12-27, re-check in the test by scanning the template, not live
  output).
- [x] make lint and ./tests/run.sh design-tokens green.

Facts:
- Consultation verdict (relayed 2026-12-27): "Ticket 0: shared tokens,
  matugen template roles and the check script, before the waybar ticket."
- DESIGN.md section 9: GTK3 CSS has @define-color but no custom properties —
  the checker enforces literals with token comments, not var().
- External review (relayed 2026-12-27): explicit EXEMPT list, automatic
  discovery, `.15s` regex fix, non-CSS template subset honesty, DESIGN.md
  section 10 aligned with what the checker enforces.
- Style file inventory verified 2026-12-27: discovery (excluding modules/apps
  vendored and the matugen templates directory) returns 7 hand-written
  *.css/*.rasi files; EXEMPT holds 10 entries = those 7 + the 3 NON_CSS
  templates. The earlier "12 files" count included modules/apps.
- modules/theming/.config/gtk-3.0/gtk.css is exempt with a "no ticket yet"
  comment: GTK window chrome has no refactor ticket (task 222 out of scope);
  recorded here and in task 222 notes so the exempt line stays traceable.

---
date: 2026-12-27
commit: `84d00b2`
files: `scripts/check-design.sh tests/design-tokens.sh`
check: Run ./tests/run.sh design-tokens: green (26 assertions). No visual change to the desktop — the checker only gates future component tickets.
done: Checker + test green (26 assertions), two mutation checks red/green, review fixes applied; user accepted.
notes: Spec 222 + tickets 223-229 published; DESIGN.md, ADR 0012, GLOSSARY terms (Marker, Surface level) written. Exempt list for the checker starts with all 12 current style files (find modules hosts -name '*.css' -o -name '*.rasi', matugen templates excluded per 223 facts).
  External review relayed 2026-12-27, five fixes ordered before commit: explicit EXEMPT list, auto-discovery of *.css/*.rasi, .15s regex + fixture, non-CSS template subset honesty, DESIGN.md section 10 aligned (done in DESIGN.md/ADR/tickets). Rofi per-side border verified empirically: rofi -dump-theme echoes '0px 0px 0px 2px' for border: 0 0 0 2px. ADR 0012 GTK-shadow claim removed as unverified. Hyprland inactive border becomes outline_variant (border_size global). Ticket 228 must check modules/idle/.config/hypr/hyprlock.conf.in.
  Mutation check 1 (hex rule) done by Check subagent: mutated rule-1 regex to ZZZ_NEVER_MATCHES_ZZZ via perl -0777 -> tests red (15 passed, 2 failed: hex.css + rgb.css 'not flagged for colour literal'); restored byte-identical (cmp) + trailing newline -> green (17 passed, 0 failed).
  Checker rewritten per external review: explicit EXEMPT list with ticket comments, auto-discovery of *.css/*.rasi under modules+hosts (excludes modules/apps vendored and the matugen templates dir — colour source; NON_CSS_TEMPLATES adds dunstrc/hyprlock.conf/kitty.conf with format-neutral subset rules), duration regex ([0-9]*\.)?[0-9]+m?s fixes .15s, stale-exempt fails loudly. Tests: 23 assertions green incl. .15s clean, 1.5s red, discovery via DESIGN_ROOT, stale-exempt, subset mode. Mutation check 2 (discovery killed): red = discovery assertion only (22 passed, 1 failed), restored byte-identical, green 23/0.
  Code review (Standards + Spec axes) fixes applied: font-weight rule now catches any value >=700 (750 fixture), spacing/radius reject non-px units (rem/% fixtures), DESIGN.md section 10 lists hsl( (checker already enforced it), discovery assertion strengthened (mirrored NON_CSS templates in the fixture tree, asserts no stale-exempt noise), subtasks ticked, '12 files' fact corrected to 7 discovered + 3 templates = 10 exempt, gtk.css exempt line traced to task 222 notes. Judgment calls kept: repeated grep-loop scaffold (each rule extracts values differently), awk fork for duration compare (one token per line, negligible). Waybar role coverage is structural (template loops {{name}}); per-role presence not verifiable without running matugen — live check deferred to user verification. Tests 26/26 green, make lint green, suite subset 230 green.
