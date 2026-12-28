---
name: mutation-check
description: Use after adding or changing a shell test to prove it catches its target behavior.
---

- Delegate it to one Check subagent. Brief: the test file, the mutation, the expected `FAIL` line. The report: red/green, the `FAIL` line, and a clean diff after restore.
- Confirm by running the specific test file (`./tests/<name>.sh`) and grepping its `FAIL` line, instead of scanning full-suite output.
- Keep a copy of the file before mutating it and restore from that copy: `git checkout -- <file>` restores the staged version, not your last edit. After restoring, re-verify the file (diff and trailing newline — `tests/style.sh` checks the latter).
- When the check is "keeps the first value", vary the stub's answer across calls: an identical answer cannot fail it.
- A mutation must stay syntactically valid: run `bash -n` on the mutated file before the test run. A red from a parse error proves nothing about behavior — re-mutate so only the target behavior changes.
- When the same helper exists as copies in several scripts (a keep-copies dedup decision, e.g. tasks 127-129), each copy needs its own mutation: mutate one copy and confirm the test covering that copy goes red. A green test for one copy says nothing about the others.
- A `sed` substitution or range extraction that matches nothing exits 0 and changes nothing: an empty file passes `perl -c` and runs rc=0, and `[@]` in a pattern is a bracket expression that misses `${arr[@]}`. Verify the artifact changed (diff or size) before drawing conclusions.
- Mutating a multi-line block: prefer `perl -0pi -e` over a `sed` range deletion (the range dies on escaping), but a block replacement can still leave an empty guard (`if [[ ... ]]; then` with no body before `fi`), which bash rejects as a syntax error — the run then fails for the wrong reason.
