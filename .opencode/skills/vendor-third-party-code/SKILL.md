---
name: vendor-third-party-code
description: Vendor or update third-party code in a module, following the repo's source, license, newline, and third-party checks.
---

Clone upstream first and copy the files unchanged. Record the source URL, the upstream commit, and the license in `THIRD_PARTY.md` and the module README. Keep the upstream license text as shipped.

- Vendored text files end with a final newline: the pre-commit hook blocks a commit without one, so append a newline when upstream lacks it. A vendored file with trailing whitespace that you keep as-is goes into the `WS_EXCLUDE` list in `tests/style.sh`.
- MIT material needs no bundled file: the shared MIT text in `THIRD_PARTY.md` covers it.
- Any other license: copy the upstream license file next to the vendored files; when the directory is an install target, exclude the license files from the install map; record every directory that holds a license file in `THIRD_PARTY.md` (`tests/third-party.sh` checks them by directory).
