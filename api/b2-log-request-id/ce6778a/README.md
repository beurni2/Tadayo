# api/b2-log-request-id at ce6778a

Evidence for `docs/plans/api-b2-log-request-id.md` (the plan's sections 5 and 6).

- `probe-of-main/`: the probe of `main` at `f00705b` behind the plan's numbers. `probe-patch.sh` is the command that applied it to `tests/src/privacy/matrix.test.ts` in a detached scratch worktree, never committed; `texts.json` is its output (13,245 texts, 1,055,557 lines with an id, 1,055,551 distinct ids, 2 texts that fit inside an id whole); `privacy.log` is that run's end (18 files, 555 tests passed); `probe.txt` is the one-sentence summary. This run used `main`'s scanner, not this branch's.
- `breakages/`: this branch's 20 planted mistakes (`breakages.py`, run against a detached scratch worktree of `main` holding this branch's four test files) and their output: 18 caught, 2 equivalent.
- `first-commit-breakages/`: the 10 planted mistakes of `e5ea2fe` (on `api/b2-matrix-reqid`, no PR) and their output: 8 caught, 2 equivalent.
- `privacy/privacy.log`: one whole local `privacy` step of this branch's code on PostgreSQL 16 made like `ci`'s: 18 files, 556 tests passed.
