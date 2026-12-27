# Waybar interactions show the OSD

**What to build:** scrolling or clicking the Waybar brightness, speaker,
microphone and media icons shows the swayosd OSD (volume, mute, brightness,
player), and with the osd module switched off the same controls keep working
through their wpctl/playerctl fallbacks without an OSD.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Brightness handlers carry `--osd`; output and input handlers delegate
      to swayosd-client for raise, lower and mute-toggle with a wpctl
      fallback; wheel step is 5% for both sinks and sources.
- [ ] Media handlers delegate to swayosd-client --playerctl with a playerctl
      fallback for play-pause, previous and next.
- [ ] A config-integrity test pins the shipped handler commands; mutation
      check recorded: dropping `--osd` from one handler turns it red.
