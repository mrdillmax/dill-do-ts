# Replace wait-iface with Pi-hole systemd ordering

Delete the custom network-interface wait script and order `pihole-FTL.service`
after the network and unbound in its systemd drop-in.

- [x] Delete `system/wait-iface/wait-iface.sh` and
  `system/systemd/pihole-FTL.service.d/wait-iface.conf`.
- [x] Update `system/systemd/pihole-FTL.service.d/wait-net.conf` to keep the
  network-online ordering and add `unbound.service` ordering (for example
  `Wants=network-online.target` and `After=network-online.target
  unbound.service`); update comments to describe systemd ordering rather than
  `wait-iface.sh`.
- [x] `lib/system.sh`: remove `wait-iface/*` from the `dns` component mapping
  and remove the `wait-iface/wait-iface.sh` install mapping to
  `/usr/local/bin/wait-iface.sh`; keep systemd drop-in mapping and validation.
- [x] Verify no live `/etc` or `/usr/local/bin` files are touched in tests; use
  temp mapping checks/stubs.
- [x] Tests: add/update coverage asserting the wait-iface script/drop-in and
  mapping are gone and the pihole-FTL drop-in orders after
  `network-online.target` and `unbound.service`; prove with mutation check in
  notes.
- [x] `make lint` and matching dns/system tests green.

Facts:
- Inventory item 70; user prefers service ordering over a wait script.
- Existing `system/systemd/pihole-FTL.service.d/wait-net.conf` has the
  network-online ordering; `lib/system.sh` maps `systemd/*` to
  `/etc/systemd/system/`.
- Task 250 may reorganize `system/` and `lib/system.sh`; coordinate/path-port
  if it lands first.

---
date: 2026-12-28
commit: `3a4ea2c`
files: `lib/system.sh, tests/system-files.sh, system/systemd/pihole-FTL.service.d/wait-net.conf, system/wait-iface/wait-iface.sh, system/systemd/pihole-FTL.service.d/wait-iface.conf`
check: No /usr/local/bin/wait-iface.sh or pihole-FTL wait-iface drop-in remains; pihole-FTL.service is active and its wait-net drop-in orders after network-online.target and unbound.service; dig @127.0.0.1 resolves domains through unbound on 127.0.0.1:5335.
done: Confirmed live: pihole-FTL runs after network-online and unbound via wait-net.conf, legacy wait-iface and waydroid drop-in are gone, DNS and web admin work.
notes: Implementation landed before formal task move while fixing live Pi-hole: wait-iface script/drop-in deleted, wait-net.conf orders after network-online.target and unbound.service, lib/system.sh mapping and tests updated.
  Test baseline: tests/dns.sh and tests/system-files.sh pass against the working tree; mutation checks pending after task move.
  Mutation checks (green restored after each): remove dns.listeningMode LOCAL from dns_pihole_apply -> tests/dns.sh FAIL "Pi-hole listening mode is not LOCAL" + repeated apply; change wait-net.conf After to drop unbound.service -> tests/system-files.sh FAIL "pihole-FTL systemd ordering is incomplete"; recreate system/wait-iface/wait-iface.sh -> FAIL "custom wait-iface script, mapping or drop-in is still present"; re-add wait-iface mapping to lib/system.sh -> same FAIL.
  make lint green after fixing pre-existing shellcheck warnings in unstaged WIP tests/install-e2e.sh (kept out of this task commit); tests/style.sh (149) and scripts/check-task-files.sh pass.
  Code-review rerun on corrected staged diff (previous staged tests/system-files.sh accidentally included WIP renames; fixed via cacheinfo). Focused mutation checks after latest test edits: drop unbound.service from wait-net.conf After -> FAIL 'pihole-FTL systemd ordering is incomplete'; recreate system/wait-iface/wait-iface.sh -> FAIL 'custom wait-iface script, mapping or drop-in is still present'; re-add wait-iface mapping to lib/system.sh -> FAIL 'custom wait-iface script, mapping or drop-in is still present'. Restored -> tests/system-files.sh 24 passed. HEAD baseline tests/system-files.sh has 16 pre-existing failures (test expects renamed 99-dill-do-ts paths from WIP tasks); working tree passes 24.
