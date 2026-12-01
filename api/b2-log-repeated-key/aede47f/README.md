# api/b2-log-repeated-key at aede47f

PR #174's third commit: the second review's findings fixed or answered (the review of `91fc2a5`; the plan's section 8). Only `tests/src/privacy/scanner.test.ts` and records change; `scanner.ts` is `91fc2a5`'s (sha256 `a794d9c4557a5445c8a0537f95f265275177786f415729e48ce12953235c0b30`), so that commit's whole `privacy` run and planted API leak (`../91fc2a5/`) stand for it. The committed test file's sha256 is `80b0c80883f799eab51911e0366bcf597cbe8488a39ac087e7393231c05b9d23`.

- `breakages-before.log` (`breakages-before.py`): round 2's four planted mistakes ("keys-only-of-plain-values", "keys-read-as-random", "keys-nested-arrays-skipped", "repeat-nested-arrays-skipped") against `91fc2a5`'s test file (sha256 `8d8ca573…` in the header), in the detached scratch worktree of `main` holding the branch's `scanner.ts`: none caught, as the review found.
- `breakages.log` (`breakages.py`): all 24 planted mistakes against the committed test file (its hash and the diff's in the header), each file's hash checked after its restore: 23 caught; "end-guard-removed" survived, as expected (a line `JSON.parse` has read ends every string).
- `scanner.log`: `scanner.test.ts` under the `privacy` suite's config (`vitest.privacy.config.ts`), with both files' hashes in the header: 117 passed.
- `format.log`, `lint.log`, `typecheck.log`, `copy-lint.log`, `guards.log`: `python3 tools/ci/ci_steps.py <step>`, each passed; these have no header.

Corrections to `../91fc2a5/README.md` (the review's N2 and N3): its line on headers holds for the five logs it lists first, not for the local checks' logs; `tests-first.log` failed at the test's first check of `logProblems` (`scanner.test.ts:2978`), after the two checks of the pino line passed; `keys-first.log` prints `expected [] to deeply equal [ Array(1) ]`, the expected text in the diff below it.
