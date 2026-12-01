# api/b2-log-repeated-key at 78e37a0

PR #174's fourth commit: the narrow fresh check of `aede47f` fixed or answered (the plan's section 9). Only `tests/src/privacy/scanner.test.ts` and records change; `scanner.ts` is still `91fc2a5`'s (sha256 `a794d9c4557a5445c8a0537f95f265275177786f415729e48ce12953235c0b30`), so that commit's whole `privacy` run and planted API leak (`../91fc2a5/`) stand for it. The committed test file's sha256 is `3b6b0171fcb051e2d4ecbfa33d969ea17de2606e34b872e2b30fc3651693ce3d`.

- `breakages-before.log` (`breakages-before.py`): the fresh check's three planted mistakes ("keys-array-values-skipped", "keys-index-constant", "repeat-inner-index-not-counted") against `aede47f`'s test file (sha256 `80b0c808…` in the header), in the detached scratch worktree of `main` holding the branch's `scanner.ts`: none caught, as the check found.
- `breakages.log` (`breakages.py`): all 27 planted mistakes against the committed test file (its hash and the diff's in the header), each file's hash checked after its restore: 26 caught; "end-guard-removed" survived, as expected (a line `JSON.parse` has read ends every string).
- `scanner.log`: `scanner.test.ts` under the `privacy` suite's config (`vitest.privacy.config.ts`), run just before the commit on top of `aede47f` (the commit its header names), with both files' hashes, the committed ones: 117 passed.
- `format.log`, `lint.log`, `typecheck.log`, `copy-lint.log`, `guards.log`: `python3 tools/ci/ci_steps.py <step>`, each passed; these have no header.

Correction to `../aede47f/breakages.py` (the check's nit 4): its comment on "repeat-nested-arrays-skipped" says "an object inside an array inside an array"; the planted change reads as an array any object two levels below an array (`[{"x":{"a":1,"a":2}}]` too). This folder's `breakages.py` says so.
