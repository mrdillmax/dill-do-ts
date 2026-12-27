# Wire the HyprMod user overlay into the Hyprland config

The overlay hook plus the floating-window rule make HyprMod changes take priority and behave like the other settings apps.

- [ ] Append to modules/hypr/.config/hypr/hyprland.lua after the final load_section("window-rules", …): an existence-guarded literal require of hyprland-gui.lua — io.open check on HOME .. "/.config/hypr/hyprland-gui.lua", close, then require("hyprland-gui") — with a comment stating why this exact form (HyprMod setup detection and Hyprland autoreload track require; errors must not be swallowed).
- [ ] Add the hyprmod-float window rule beside the other settings-app rules in window-rules.lua: class ^io.github.bluemancz.hyprmod$, float, center, size 900x600 (pavucontrol/nwg-look pattern; size tuned after the live visual check).
- [ ] New tests/hyprmod.sh per tests/AGENTS.md: hook present and positioned after the window-rules section, rule present, Hyprland --verify-config green in a temporary $HOME with and without a fake overlay; one mutation check recorded in notes.
- [ ] make lint and ./tests/run.sh hyprmod catalog control-center green.

Facts:
- Hook form is the consultation verdict, verified against upstream hyprmod@main hyprmod/core/setup.py: the detection regexes match literal dofile("…")/require("…") calls; pcall(dofile, …) is missed by the text fallback, and setup's include write uses os.replace on the unresolved path (would replace the stow symlink with a regular file if detection failed).
- The repo already requires a config-root module the same way (colors) and precedes user layers with the mouse-tuner override loaded after defaults ("loaded after the defaults and win" comment in hyprland.lua).
- Binds stack in Hyprland; HyprMod emits an unbind before replacement binds (upstream hyprmod/binds/override_state.py) — no repo-side unbind logic.
- Live check (consultation's pre-merge test): override one bind, one submap-shared combo and one window rule in HyprMod, reload, inspect hyprctl binds.
