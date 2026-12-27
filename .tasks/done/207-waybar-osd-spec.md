# Waybar interactions show the OSD; the brightness OSD draws once

**Status:** ready-for-agent

## Problem Statement

The swayosd OSD appears when the physical brightness and volume keys are
pressed, but nothing appears when the same changes are made through the
Waybar: scrolling or clicking the brightness icon, the speaker icon, the
microphone icon or the media icon changes the value silently. Separately,
the brightness OSD from the keys sometimes flickers for a millisecond in a
text-only variant ("Brightness 35%") before the usual icon-plus-bar variant
draws, more often during fast key presses.

## Solution

Every Waybar interaction that changes brightness, output volume, microphone
volume or media playback shows the swayosd OSD, with the same look the keys
already produce. The brightness OSD draws in a single pass (icon plus bar),
so the millisecond text flicker is gone. When the osd module is switched off
through the control center, the Waybar controls keep working without the OSD
instead of breaking.

## User Stories

1. As a laptop user, I want the brightness OSD to appear when I scroll or
   click the Waybar brightness module, so that I see the new level without
   watching the bar.
2. As a user, I want the brightness OSD to draw in one pass (icon plus
   progress bar), so that no text variant flickers for a millisecond during
   fast key presses.
3. As a user, I want scrolling the Waybar speaker icon to show the volume
   OSD, so that the feedback matches the volume keys.
4. As a user, I want clicking the speaker icon to show the mute OSD, so that
   the mute state is visible at the moment I change it.
5. As a user, I want scrolling and clicking the Waybar microphone icon to
   show the microphone OSD.
6. As a user, I want clicking the Waybar media icon to show the player OSD
   for the played command.
7. As a user who switched the osd module off in the control center, I want
   the Waybar volume, mute and media controls to keep working without an
   OSD, so that disabling the OSD never breaks audio or media controls.
8. As a desktop user with an external monitor, I want Waybar brightness to
   keep working through the existing brightness helper and to show the OSD.
9. As a maintainer, I want the suite to pin the single-action brightness OSD
   call and the shipped Waybar handler commands, so that a regression
   (flicker returning, OSD missing on Waybar) fails the tests.
10. As a maintainer, I want the swayosd tool reference to record that one
    client call carrying both message and progress flags draws the OSD
    twice, so the flicker mechanism is not re-derived.

## Implementation Decisions

- Waybar audio handlers delegate to `swayosd-client` for sink and source
  volume raise, lower and mute-toggle, with a `wpctl` fallback when the
  client fails (server absent), so the osd control-center toggle degrades
  to no OSD instead of breaking the controls.
- Waybar brightness handlers reuse the existing brightness helper with its
  `--osd` flag; the helper's OSD call switches to a single custom-progress
  action carrying the brightness icon and drops the message flag, because
  one client call with both message and progress flags pushes two D-Bus
  actions and the server redraws the window twice (the flicker).
- Waybar media clicks delegate to `swayosd-client --playerctl` with a raw
  `playerctl` fallback.
- Wheel step for output volume follows swayosd's default 5%, matching the
  keys; the microphone wheel step unifies from 1% to 5%.
- OSD look stays icon plus progress bar with no percentage text; the
  packaged swayosd defaults apply (no custom config.toml).
- The logic lives in the shipped Waybar config handlers and the brightness
  helper; no new wrapper scripts are introduced.

## Testing Decisions

- Good tests assert external behaviour: the invocations a stubbed tool logs
  and the commands the shipped config carries, never internal structure.
- Extend the existing stubbed brightness-helper test: a run with `--osd`
  logs exactly one `swayosd-client` invocation carrying `--custom-progress`
  and no `--custom-message`. Prior art: the same file's stub-log assertions.
- Add one config-integrity test for the Waybar handlers (block extraction
  in the style of the hypr config integrity test): brightness handlers
  carry `--osd`; audio handlers contain a `swayosd-client` command with a
  `wpctl` fallback; media handlers contain `swayosd-client --playerctl`
  with a `playerctl` fallback. Running Waybar headless is impossible here
  (documented gamescope gap), so the shipped handler strings are the
  highest feasible seam.
- Every new or changed assertion gets a mutation check per the test
  conventions.

## Out of Scope

- Touchpad gestures for brightness or volume.
- Keyboard backlight OSD and the swayosd libinput backend.
- swayosd config.toml customisation (show_percentage, duration, margins).
- Waybar visual or style changes.

## Further Notes

- The flicker mechanism was verified against the swayosd 0.3.2 source
  (`osd_window.rs` custom_message vs custom_progress, `application.rs`
  action dispatch) and the flag-composition note in the swayosd tool
  reference.
- `GLOSSARY.md` gained the OSD term during the design interview.
- While implementing, add the two-draws consequence to the swayosd tool
  reference's disagreements section.

---
date: 2026-12-27
commit: `44616d8`
files: `modules/hypr/.local/bin/brightness-adjust.sh tests/brightness.sh tests/waybar-osd.sh modules/waybar/.config/waybar/config.jsonc`
check: Brightness keys: OSD draws once (icon+bar, no text flash); waybar icons show OSD for brightness/volume/mic/media.
done: Both tickets verified live by the user.
