# Waybar monitor test vs mpris on-click mismatch

tests/waybar-monitor.sh asserts the mpris module has no on-click key, while
modules/waybar/.config/waybar/config.jsonc deliberately defines mpris click
actions (swayosd delegation, verified against the 0.16.0 source per the
config comment). One of the two is stale; the test fails on a clean HEAD
(16 passed, 1 failed), found while landing ticket 224.

Blocked by: none.

- [ ] Decide which side is current: read the mpris click contract against
  the installed waybar source/docs; if the clicks are intended, update the
  test assertion (and its pass message) to the click contract; if the test
  is intended, remove the on-click keys from the config and the config
  comment.
- [ ] ./tests/run.sh waybar-monitor green on the fixed side; mutation check
  recorded in notes.

Facts:
- tests/waybar-monitor.sh asserts `."mpris" | has("on-click") | not`.
- config.jsonc carries on-click/on-click-middle/on-click-right on mpris with
  a comment block citing the 0.16.0 source (mpris.cpp).
- Found 2026-12-27 during task 224; reproduced on HEAD via git stash.
