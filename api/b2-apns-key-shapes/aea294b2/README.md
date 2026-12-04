# api/b2-apns-key-shapes at aea294b2

The third commit of PR #187 (plan `docs/plans/api-b2-apns-key-shapes.md` on the branch, sections 3 and 4): the fixes for the narrow check of `ffb0964f` (`review2.md`, one fresh subagent, the second and last round: nothing must-fix, one should-fix, four nits). The shapes test holds the byte-order mark before the body alone and a `%` after the key; `services/worker/src/apns.ts` is unchanged since `ffb0964f`. No secret is here: every key in these runs and probes is made for the run and thrown away.

How the runs were made: Node 26.13.1 throughout, with `--fsModuleCache=false` for the targeted runs and the planted mistakes (`runs.sh`); their logs' headers hold the sha256 prefixes of `services/worker/src/apns.ts`, `apns.test.ts` and `start.test.ts`, which match the commit's. The `ci_steps.py` logs are `ci`'s own commands; they ran on the tree before the commit, `guards.log` after it.

- `tests-first.log`: `main`'s `apns.ts` (`1122f7d`) with this commit's tests: 2 of 33 failed, the two key tests.
- `after.log`: five runs in a row with this commit's files: 33 passed each time.
- `breakages.log`: twelve planted mistakes (K2 to K13), each alone, the file restored and its hash checked after, all caught. K2 is caught by `apns.test.ts` failing to load (its module-level key is read from PEM with line breaks), so its log counts `start.test.ts`'s 11 tests alone.
- `breakages-before.log`: K12 (the byte-order mark kept) and K13 (the match anchored) against the second commit's `apns.test.ts`, put in place by hand and restored after: both passed.
- `review2.md` and `review2-probes/`: the narrow check as its subagent wrote it, and its probes as it left them.
- `format.log`, `lint.log`, `typecheck.log`, `copy-lint.log`, `unit.log` (110 files, 2,039 tests), `guards.log`: `python3 tools/ci/ci_steps.py <step>`, all passed.

The check's four `.pem` files (a DSA key it made with a local `openssl` for one probe, in four forms) were copied here with its probes and then removed in the next commit: throwaway keys that sign nothing, but a key file has no place in the evidence. The probe that read them, `probe4.mts`, is kept.
