# Waybar interactions show the OSD

**What to build:** scrolling or clicking the Waybar brightness, speaker,
microphone and media icons shows the swayosd OSD (volume, mute, brightness,
player), and with the osd module switched off the same controls keep working
through their wpctl/playerctl fallbacks without an OSD.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [x] Brightness handlers carry `--osd`; output and input handlers delegate
      to swayosd-client for raise, lower and mute-toggle with a wpctl
      fallback; wheel step is 5% for both sinks and sources.
- [x] Media handlers delegate to swayosd-client --playerctl with a playerctl
      fallback for play-pause, previous and next.
- [x] A config-integrity test pins the shipped handler commands; mutation
      check recorded: dropping `--osd` from one handler turns it red.

---
date: 2026-12-27
commit: `44616d8`
files: `modules/waybar/.config/waybar/config.jsonc tests/waybar-osd.sh docs/agents/tool-docs/audio.md docs/agents/tool-docs/waybar.md docs/agents/tool-docs/INDEX.md`
check: Scroll/click the waybar brightness, speaker, mic and media icons: swayosd OSD appears; with the osd module off (control-center) volume/mute/media still change via wpctl/playerctl without OSD.
done: Waybar brightness/volume/mic/media interactions show the swayosd OSD; controls fall back to wpctl/playerctl when the osd module is off.
notes: Q3(a)/Q4/Q5: handlers delegate to swayosd-client (output/input raise/lower/mute-toggle; playerctl play-pause/prev/next) with wpctl/playerctl fallbacks so the osd toggle degrades to no OSD; wheel step 5%. Mutation round 1 survived (block grep masked a missing suffix) - test strengthened to count handlers vs --osd; round 2 RED on 'FAIL brightness handlers without --osd', restore GREEN 4/4.
