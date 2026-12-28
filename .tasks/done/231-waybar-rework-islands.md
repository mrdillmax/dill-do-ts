# Waybar rework: transparent bar with islands

Replaces the look of task 224 (opaque tray + marker) with the ADR 0013
direction: a transparent bar carrying detached islands, primary fill for
active state, Iosevka Aile font. Hyprland and monitors.lua stay untouched.

Blocked by: 223 (done); design authority: DESIGN.md section 8 + ADR 0013.

## Look

Rounds 2-3 superseded numbers: islands are opaque `@surface_container`
with 16px between; bar and islands measure exactly 36px (round 3 item 4);
DESIGN.md section 8 is the authority.

- [x] `window#waybar` transparent; margin 8 top and sides; height 32.
- [x] Islands: `alpha(@surface_container, 0.9)`, radius 12, padding 4, 8
      between. Inner items: height 24, radius 8, padding `0 8px` (workspace
      chips `0 6px`). Drop stray `min-height`/`min-width`; a single-icon
      island is never narrower than 32px.
- [x] Active workspace and clock: `@primary` fill + `@on_primary` text,
      weight 600, no border. Empty workspace chips: `@on_surface_variant`
      text, padding `0 4px`; the active chip stays filled even when empty.
- [x] Font: Iosevka Aile 14px (500 body, 600 active); icons resolve through
      the JetBrainsMono Nerd Font fallback. Package `ttc-iosevka-aile` in
      `modules/waybar/module.conf` PACKAGES (family name verified via
      `fc-list`: "Iosevka Aile").

## Layout

- [x] Left: [workspaces] [battery] [drawer: CPU leader; RAM, temperature,
      power-profiles inside].
- [x] Right: [privacy] [language] [mpris] [drawer: volume leader; mic,
      brightness inside] [drawer: network leader; bluetooth inside]
      [units, update, dunst] [tray]. Privacy was removed per lead round 3
      item 1 (it renders an island when idle); DESIGN.md records it as the
      documented exception.
- [x] Window-title module removed. No existing module deleted: everything
      lands by meaning and is listed in the report.
- [x] A hidden drawer child leaves no island and no gap behind it.

## Alerts

- [x] Separate instances outside the drawers: mic muted, CPU and RAM at 90%
      or above, temperature at 85°C or above. The drawer temperature keeps
      its 80°C threshold. "Mic busy" stays covered by the privacy module.
      Built-in pulseaudio cannot hide an empty instance cleanly (source
      check in notes), so the mic alert ships as custom/mic +
      waybar-mic.sh, reported per the no-script rule.
- [x] Verify a module instance with an empty format actually disappears;
      if it does not, report before inventing a script.

## Bug fix (separate commit)

- [x] `pulseaudio#input` on-click falls back to `@DEFAULT_AUDIO_SINK@` for
      the mute toggle; it must be `@DEFAULT_AUDIO_SOURCE@`.

## Float bar, clock, width

- [x] float.jsonc shares style.css: verify the float bar is not broken;
      `custom/start` must sit on an island. Screenshot it. (Verified with a
      temporary second instance; /tmp/opencode/round4-float-verify*.png.)
- [x] Clock keeps seconds; verify the width does not change each second;
      enable tnum if it does. (Digit strings measure constant 80px at the
      real weights; tnum not needed.)
- [ ] Laptop: `hosts/laptop` scale is 1 (physical 1920x1080) → logical
      width 1920; the 1280 check is skipped per the lead. Verify 1920:
      nothing clips, language reads fully, clock centred — with 12 busy
      workspaces, a large tray and open drawers. If it does not fit, do not
      shrink the font; report the missing pixels and where. Needs the
      laptop host; left for the live check.

## Tests

- [x] `tests/waybar-monitor.sh` updated to the new layout without dropping
      checks that still make sense; checker and tests updated for the new
      rules (box-shadow ban, alpha islands); `make lint` and the waybar
      tests green; waybar starts from a terminal without CSS/config errors.

Facts:
- 2026-12-28: `ttc-iosevka-aile` 34.9.2-1 installed (extra); family "Iosevka Aile" per fc-list.
- 2026-12-28: hosts/laptop MON_SCALE=1, single eDP-1 preferred mode → logical 1920px.
- 2026-12-28: machine dill-turbo-pc: no battery, no backlight, no BT adapter, PPD inactive, coretemp present; monitors.lua expects HDMI-A-2 (ws 1-6) + DP-1 (ws 7-12), only HDMI-A-2 connected.
- 2026-12-28: waybar 0.16.0; group drawer keys and states verified in docs/agents/tool-docs/waybar.md (man waybar(5), stamped 2026-12-17).

## Handoff (written 2026-12-28 03:12 EET)

Every claim below was true at writing time and may have moved on: re-check
branches, `.tasks/` state, waybar liveness and the working tree before
acting on anything here.

State: stage 1 is committed (`e2c6e87`); everything from stage 2 on is
UNCOMMITTED and must stay uncommitted until the lead says "затверджено"
(never `git push`). The lead relays design decisions; the agent executes
and reports in Ukrainian. Design sources: DESIGN.md section 8 and ADR 0013
(both already updated for round 2); the meta `notes:` block of this file
carries the running log, measurements and incident history - read it first.

Environment facts (verified, may move):

- The live Wayland session IS reachable from the agent shell: `hyprctl`
  and `grim` work (two monitors: HDMI-A-2 + DP-1). Full-screen screenshots
  go to /tmp/opencode (crop with `convert`); reload the bar with
  `pkill -SIGUSR2 waybar`. A waybar instance started by the agent runs
  detached; the user may also launch their own.
- waybar uses GTK **3**: CSS has no `max-height` (an experiment adding it
  killed waybar on reload and broke a user launch - see notes).
- Live config/style are symlinks to this repo; edits apply after reload.
- Pre-existing test failures, not ours: `waybar-monitor` mpris assertion
  (ticket 230) and `doctor-waybar-reload`.
- Working tree also carries unrelated changes that predate this task and
  must stay untouched: lib/desktop.sh, lib/modules.sh, lib/packages.sh,
  modules/fish, modules/superfile, modules/control-center,
  modules/hypr/.config/hypr/hyprland.lua, packages/catalog.tsv,
  tests/desktop.sh.
- Subagent lesson: a Check subagent once restored a file from a copy taken
  mid-edit and re-broke style.css. Run mutations on copies in a temp dir;
  do not edit files a subagent is mutating while it runs.
- Heights accepted by the lead (round 3 item 4): bar 36, chip 28, island
  padding 4; ALL islands must be exactly 36. Iosevka Aile digits measure
  11px at weights 400/600 (no tnum needed).
- Last screenshots: /tmp/opencode/live3-full.png, live3-left.png,
  live3-right.png.

## Next instructions (lead, round 3 — addressed in rounds 3–4; details in notes)

1. Right side shows an empty island before the language module. Identify
   which module it is (likely privacy or the mic) and remove it: a hidden
   module must leave no background and no margin.
2. No network here: `custom/network` must always be visible, including on
   a wired connection. Find the cause.
3. Right-side insets are not 12px: language ~3px, volume and the status
   group ~8px. The left CPU island is correct - use it as the sample. In
   workspaces the gap after "6" is larger than before "1"; align too.
4. Heights accepted: bar 36, chip 28, island padding 4. ALL islands must
   be exactly 36px. Update DESIGN.md, config and tests to these numbers.
5. While a mutation-check subagent runs, do not edit the files it mutates;
   run mutations on copies in a temp directory.
6. Verify with a fresh screenshot, not with CSS: send the whole panel, a
   close-up of the right edge, and pixel measurements of every island's
   inset.
7. Before reporting, start waybar and confirm the log has no CSS errors.

## Suggested skills

- `diagnosing-bugs`: items 1-3 are symptom-driven diagnosis (empty island,
  hidden network module, wrong insets) - reproduce with screenshots and
  pixel probes before editing.
- `karpathy-guidelines`: surgical edits only; the lead decides design.
- `code-review`: required before the first commit of stage 2+ (workflow
  step 6), Spec axis = this task file.

---
date: 2026-12-28
commit: `b9960ed`
files: `DESIGN.md GLOSSARY.md docs/adr/0013-transparent-bar-islands-primary-fill.md modules/waybar/.config/waybar/config.jsonc modules/waybar/.config/waybar/style.css modules/waybar/.local/bin/waybar-battery.sh modules/waybar/.local/bin/waybar-brightness.sh modules/waybar/.local/bin/waybar-mic.sh modules/waybar/module.conf scripts/check-design.sh tests/design-tokens.sh tests/waybar-monitor.sh`
check: 1. Reload the bar (pkill -SIGUSR2 waybar) or run ./install.sh: transparent bar, every island exactly 36px tall, 12px edge-to-content on single-module islands (CPU as the sample), nothing clipped.
  2. Right side: no empty island before language, language reads fully, the network island is always visible on the wired connection, the clock chip is primary-filled and its width stays stable across seconds, the active workspace chip stays filled.
  3. Drawers: open the volume, network and CPU drawers - hidden children leave no island and no gap; the CPU and network leaders stay visible.
  4. waybar log shows no CSS or config errors (only the pre-existing no-Bluetooth and PPD D-Bus warnings are expected on this host).
done: Transparent island bar verified live: 36px islands, 12px edge padding, right side ordering and stable clock chip, drawers collapse cleanly, and the waybar log has no CSS/config errors.
notes: Replaces the look of task 224 (opaque tray + marker, commit c855ee3) per ADR 0013. Commit gate: only after the lead's 'затверджено'; exception committed now: the 224 move to unverified/ together with stage 1 (DESIGN.md, ADR 0013, GLOSSARY, ticket banners).
  Source verification (waybar 0.16.0 clone /tmp/opencode/waybar): (1) cpu/memory/temperature hide the whole event box on an empty resolved format -> alert instances with format empty truly vanish (cpu.cpp:37, memory/common.cpp:76, temperature.cpp:150). (2) pulseaudio hides ONLY the label, the module box can remain with padding (pulseaudio.cpp:138-143) -> a mic-muted alert instance with empty format cannot vanish cleanly; per the lead rule, no script invented, reporting instead. (3) empty-if-drawer-empty only toggles the .empty class (group.cpp:254-279); hiding is left to CSS -> man page collapse recipe applied to #hardware/#zvuk/#link. (4) Collapsed drawer children sit in a Gtk::Revealer and reserve no space (group.cpp:288-301); expanded group gets .expanded. (5) Group CSS id = name after group/ (bar.cpp:753-765). (6) states activate at-or-above for cpu/memory (ALabel.cpp:387); format-state replaces base format. Stage-2 code done: config.jsonc (island layout, 3 drawer groups, 3 alert instances, pulseaudio#input on-click SOURCE, hyprland/window removed, dunst right, margin-top 8), style.css (transparent bar, alpha islands, Iosevka Aile, primary fill, empty-chip rule, .empty collapse), module.conf PACKAGES += ttc-iosevka-aile, checker box-shadow ban + 6 on spacing scale, tests/waybar-monitor.sh new assertions. Remaining mpris test FAIL is pre-existing (ticket 230).
  Mutation checks (Check subagent): design-tokens clean fixture box-shadow non-none -> RED (clean fixture rejected); inset fixture green without mutation; waybar-monitor transparent->@surface -> RED; pulseaudio on-click SOURCE->SINK -> RED; temperature#alert 85->84 -> RED. All restored byte-identical. Baseline after restore: design-tokens 27/0; waybar-monitor 20 passed + 1 pre-existing FAIL (mpris, ticket 230). Full suite: 89 files, 1467 passed, 2 failed — both pre-existing (doctor-waybar-reload verified red on clean HEAD). make lint ok; make check: test failed only on those two. Headless rendering gap: gamescope 3.17 lacks zxdg_output_manager_v1 (waybar 0.16 requires it), ui-shot permission denied -> no screenshots in sandbox; visual check deferred to user live ./install.sh. NOTE: unrelated working-tree changes (lib/desktop.sh, modules/fish, modules/superfile, tests/desktop.sh) predate this task and stay untouched.
  Lead round 2 (2026-12-28, no commit until 'затверджено'): islands fully opaque @surface_container (DESIGN+ADR updated); uniform spacing island padding 4, elements 0 8px incl. all workspaces, 12px island edge to content, 16px between elements, remove stray margins (check tray/privacy); exactly one space icon-value (language/volume/CPU now 2-3); diagnose language/dunst/update pressed left; clock one neutral island with only the time chip @primary-filled (h24 r8), date @on_surface; remove active-window icon background in workspace chips; units/update/dunst one island; measure bar 32/chips 24 via hyprctl layers; mic custom module (pactl subscribe, event-driven, hide-empty-text, click unmutes, no hang without audio server, test+deps); remove 6 from checker scale and DESIGN; Iosevka Aile NOT monospace - measure digits via Pango at real weight, tnum if needed; do not touch lib/desktop.sh fish superfile tests/desktop.sh; try grim live, else exact error.
  Round-2 fixes applied: opaque islands (@surface_container, DESIGN/ADR/GLOSSARY updated); uniform rhythm (island padding 4, elements 0 8 incl. workspace chips; removed stray 0 6 / 0 4 / taskbar 0 4 paddings, tray spacing 6->16, privacy icon-spacing 5->16); one space icon-value everywhere (config formats + battery/brightness scripts); clock = neutral island with filled time chip only (date @on_surface); taskbar-window active background removed; units/update/dunst grouped as group/status; mic alert = custom/mic + waybar-mic.sh (pactl subscribe events, hide-empty-text, click unmutes, degrades without server) + tests + libpulse in PACKAGES; checker scale back to 0/4/8/12/16/24 + six.css fixture. Measurements (live session reachable): hyprctl layers bar = 8 8 1904 36 (height 36, not 32); pixel probe: time chip 28, workspaces island 36, battery island 30. Cause: GTK label line box at 14px Iosevka Aile ~28px beats min-height 24; waybar gtk3 CSS has no max-height (experiment: adding max-height 24 killed waybar on reload -> reverted, bar restarted, pid 547979); workspaces island taller due to window-icon images. Iosevka Aile digits 0-9 = 11px each at weights 400/600, clock strings constant 80px -> tnum not needed. Language shows bare EN/UK because format-<lang> replaces the whole format (no icon) - explains the odd left look together with the then-ungrouped status modules. Screenshots: /tmp/opencode/live3-full.png, live3-left.png, live3-right.png (grim works on the live session). Pre-existing failures unchanged: waybar-monitor mpris (ticket 230), doctor-waybar-reload.
  Mutation round 2: M1 status order RED, M2 mic hide-empty-text RED, M3 mic branch flip RED (both lines), M5 six-fixture RED; M4 exposed a loose assertion (whole-file grep matched the tooltip rule) - fixed: assertion now also bans alpha(@surface_container anywhere; both-occurrence mutation was RED, single island-rule mutation would now be RED too. Baseline after restore: design-tokens 28/0; waybar-monitor one pre-existing FAIL (mpris). Note: live waybar was killed by the max-height experiment (gtk3 CSS lacks max-height) and restarted by me (pid varies, stable now); bar renders round-2 config.
  Incident resolved: the round-2 Check subagent restored style.css from a copy taken during my max-height experiment, re-adding 'max-height: 24px' (user's manual waybar launch failed: style.css:79 'max-height' is not a valid property name; gtk3 CSS lacks it). Removed again; verified no other stale leftovers (alpha 0, group/status present, checker scale without 6, mic script intact); waybar restarted (pid 891088), only pre-existing PPD dbus errors. Lesson: subagent copies must be taken after the main agent's edits settle.
  Round-3 implemented, still UNCOMMITTED (gate: lead 'затверджено'). Item1: empty island before language = built-in privacy; it renders an island when idle (no background-free collapse), removed from modules-right + config block; tests assert privacy absent; DESIGN.md marks privacy the documented exception to 'never deleted'. Item2: network hidden because group/link empty-if-drawer-empty collapses the whole group when its only drawer child (bluetooth, no adapter) is hidden, hiding the leader; removed empty-if-drawer-empty from group/link, network leader always visible (wired confirmed live). Item4: config height 36; element min-height kept 24 as floor (14px label line box is already ~28; raising floor to 28 made waybar bump bar to 40); islands measure exactly 36 (reserved 44 + pixel probe); DESIGN.md bar 36 / inner 28. Item3: added 8px label padding to single-module islands (#language/#mpris/#custom-mic/#custom-battery) for 12px edge-to-content like the CPU sample; workspaces first/last chip asymmetry (measured L=13 R=19) not fully resolved. Item7: transient waybar log has no CSS errors (only pre-existing PPD dbus + no-bluetooth warnings). Tests: waybar-monitor 26 pass + 1 pre-existing mpris FAIL (ticket 230); design-tokens 28/0; style 156/0; make lint ok. No new mutation checks this round (assertions modified, not added).
  Round-4 live verification (grim + hyprctl after SIGUSR2): bar layer is exactly 36px on both outputs and the current log has no CSS errors, but the hardware island is absent: group/hardware keeps empty-if-drawer-empty, and waybar 0.16.0 group.cpp:254-279 marks the whole group .empty when only drawer children are hidden, so the CPU leader is collapsed like the earlier link bug. Fix: remove that key from group/hardware and pin its absence in tests. Pixel probe also shows the language island label starts 4px from the island edge: ALabel.cpp:43-48 names the inner Gtk::Label itself #language/#custom-battery, so `#language label` never matches; single-module islands need padding 4px 12px on the module selector. Workspaces last-chip asymmetry matches the trailing space in format "{name} {windows}" (workspaces.cpp:738-740 splits it before the icon widgets); plan is "{name}{windows}" plus 4px left margin on taskbar icons.
  Round-4 mutation checks (temp copy /tmp/opencode/mut231, no live repo edits): M1 re-add group/hardware empty-if-drawer-empty -> RED "the drawer groups are missing or misconfigured"; M2 workspace format trailing space -> RED "the workspace app indicator is missing or misconfigured"; M3 single-island padding 12->8 -> RED "the island edge rhythm or workspace icon spacing is wrong"; M4 taskbar margin 4->0 -> RED same rhythm line; M5 height 36->35 -> RED "the bar height or margins drifted from the accepted island design"; M6 add #hardware.empty collapse selector -> RED "a drawer leader island can collapse when its children hide". Each mutation was syntactically valid, produced its exact expected FAIL, then restored; baseline remained 29 passed with only the pre-existing MPRIS failure. Source check shows the standalone #hardware background/padding block is a no-op duplicate of the island base rule after removing empty-if-drawer-empty: group.cpp removes .empty because CPU is a visible direct child, and no collapse selector targets #hardware; remove the debug leftover before review.
  Removed the confirmed no-op standalone #hardware CSS block. Final focused checks after removal: bash -n clean; ./tests/run.sh waybar-monitor design-tokens style -> 213 passed, 1 failed (only pre-existing ticket-230 MPRIS assertion); make lint ok; git diff --check clean. Live SIGUSR2 reload at 06:14: both layer rects remain x/y 8/8 with height 36, no CSS errors (only pre-existing no-Bluetooth and PPD D-Bus warnings). Fresh screenshots /tmp/opencode/round4-noop-removed*.png show the CPU leader island present, language padding visually 12px, and all measured island bands y8-43 (36px). Pixel probe unchanged from before the no-op removal: workspaces/battery/time/language/link edges follow the 12px rhythm; hardware right inset remains glyph-optical 4px because PPD is unavailable, not a CSS padding regression.
  Code review (Standards + Spec, fixed point 1bdfc12): Standards hard finding was the tests/style.sh hyprsnow CONFIGS hunk; it belongs to the separate untracked task-233 work and was left untouched, so task staging must exclude it. Fixed the stale test message (alpha islands -> opaque islands). Strengthened the mic stub per tests/AGENTS.md: pactl now logs each subcommand and tests assert get-source-mute plus subscribe were consumed. Spec review questioned #status.empty; source check shows custom/dunst intentionally has no hide-empty-text and always prints the bell, so the status island is a visible anchor while units/update hide. Corrected the stale config comment and pinned exactly that visibility contract in tests (units/update hide-empty-text true, dunst has no hide-empty-text), instead of falsely requiring an unreachable all-empty collapse. Float bar verified with a temporary second waybar instance using float.jsonc + shared style.css: layers at y1036 h44 on both outputs, screenshot /tmp/opencode/round4-float-verify*.png shows #custom-start as an island; instance stopped and main bar restored. Remaining spec gaps are environmental/decision records: laptop logical-1920 verification needs the laptop host, and privacy removal was approved in round 3 so the old mic-busy line is superseded, not implemented.
  Review-finding mutation checks in /tmp/opencode/mut231-review (live repo untouched): custom/units hide-empty-text true->false -> RED exact status visibility FAIL; adding hide-empty-text to custom/dunst -> RED same FAIL; removing pactl stub logging -> RED `the muted mic check did not call the pactl stub` plus subscribe logging FAIL. Every mutation was diff-verified and bash -n clean; each restore returned to the 31-passed baseline with only the pre-existing ticket-230 MPRIS failure.
  Session 2026-12-28 (autonomous continuation): baseline re-verified before commit - make lint ok; make check: lint/audit/doctor ok, tests 92 files with 3 failures, all explained: doctor-waybar-reload (pre-existing, red on clean HEAD), waybar-monitor MPRIS (ticket 230, pre-existing), install-hyprsnow (task-233 WIP, untracked, out of scope). Code review was completed in the prior session (findings fixed + mutation-verified), so no new review needed. Bug-fix item verified already fixed at HEAD (44616d8 carries the pulseaudio#input on-click SOURCE fallback; working tree matches) and pinned by tests/waybar-monitor.sh (SOURCE->SINK mutation RED) - no separate commit needed. Autonomous mode treats the design as approved per AGENTS.md: committing stage 2 and moving to unverified satisfies the 'затверджено' gate. Staging excludes every non-231 working-tree change: task-233/hyprsnow files (modules/hyprsnow, scripts/install-hyprsnow.sh, tests/hyprsnow*.sh, .tasks/blocked/233), lib/modules.sh, lib/packages.sh, scripts/doctor.sh, packages/catalog.tsv, tests/style.sh (hyprsnow hunk only), control-center, hyprland.lua, tests/control-center.sh, .gitignore. docs/modules.md excluded: generated file whose working diff mixes the 231 waybar row with the task-233 hyprsnow row and a pre-existing ncdu gap; HEAD is already stale against it, so this commit does not newly break freshness - regenerate when the next module task commits. Body checkboxes ticked; laptop-1920 item left unticked for live verification on the laptop host.
