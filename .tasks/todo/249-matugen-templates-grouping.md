# Group matugen templates into folders and align their structure

Apply the 246 convention to `modules/matugen/.config/matugen/templates/` (23
files, flat today): group related templates into folders if 246 decides so,
update `matugen/config.toml.in` mappings, and align section grouping and
comments inside each template without changing any rendered byte.

- [ ] Map every template to `config.toml.in` (25-ish entries) before moving;
      record which module consumes each output.
- [ ] Move templates into the convention's folder layout and update every
      `config.toml.in` input path; verify each output path is unchanged.
- [ ] Group sections and comments inside templates per 246; preserve
      placeholder syntax and rendered output byte-identical (compare old vs
      new render like `tests/stow-link.sh` render checks).
- [ ] Update tests and docs that name template paths (theme-templates,
      design-tokens exempt list, THIRD_PARTY.md if any).
- [ ] `make lint`, `./tests/run.sh` green; mutation check on a moved mapping
      or render compare.

Notes: blocked by 246 (folder decision). Spec 245. Files such as
       `system24.css`, `obsidian.css`, `user.css`-style vendored templates
       may be leave-as-is per 246 inventory; only regroup what is hand-
       written.
