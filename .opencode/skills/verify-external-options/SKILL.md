---
name: verify-external-options
description: Verify options, output formats, claims, and Arch setup answers for external tools such as Hyprland, systemd, playerctl, or dunst before writing, parsing, or changing them.
---

Verify an external tool's options before writing them; tests cannot catch wrong names. Sources in order:

1. `docs/agents/tool-docs/`: stamped, installed-version-verified references (Hyprland Lua API, dispatchers, window rules, hyprctl, gotchas, upstream bugs). Search `INDEX.md`; `INVENTORY.md` maps tool -> config location -> installed version.
2. Existing repo usage of the same tool (grep): repo scripts match the installed versions, while `man` pages and wikis can lag.
3. `--help`, `man`, then `websearch`.

Researching an external repo: shallow-clone it into a temp directory outside the repo (`mktemp -d`) and read the files — a github.com HTML fetch returns mostly page navigation.

Arch-level question about this setup (pacman semantics, AUR/yay, bootloader/UEFI, GPU drivers, Hyprland prerequisites, audio stack, btrfs snapshots, update policy): read `docs/agents/arch-wiki/INDEX.md` first — one stamped summary per topic, verified against this repo; the numbered list above answers tool-option questions.

When code parses a tool's output, verify the format against the tool itself (its source, docs, or a real invocation): a repo parser or stub shows intent, not format.
