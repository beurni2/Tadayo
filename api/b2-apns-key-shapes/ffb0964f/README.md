# api/b2-apns-key-shapes at ffb0964f

The second commit of PR #187 (plan `docs/plans/api-b2-apns-key-shapes.md` on the branch, sections 2 to 4): the fixes for its review of `b8f00161` (`review1.md`, one fresh subagent at privacy depth: nothing must-fix, one should-fix, four nits). `derOf` takes out every space first (Unicode's, the byte-order mark and the zero-width ones too) and matches the marker lines without theirs; a case holds the base64 check; each refusal's message is asserted whole. No secret is here: every key in these runs and probes is made for the run and thrown away.

How the runs were made: Node 26.13.1 throughout, with `--fsModuleCache=false` for the targeted runs and the planted mistakes (`runs.sh`); their logs' headers hold the sha256 prefixes of `services/worker/src/apns.ts`, `apns.test.ts` and `start.test.ts`, which match the commit's. The `ci_steps.py` logs are `ci`'s own commands; they ran on the tree before the commit, `guards.log` after it.

- `tests-first.log`: `main`'s `apns.ts` (`1122f7d`) with this commit's tests: 2 of 33 failed, the two key tests.
- `after.log`: five runs in a row with this commit's files: 33 passed each time.
- `breakages.log`: ten planted mistakes (K2 to K11), each alone, the file restored and its hash checked after, all caught. K2 is caught by `apns.test.ts` failing to load (its module-level key is read from PEM with line breaks), so its log counts `start.test.ts`'s 11 tests alone. K6 (the base64 check gone), which passed at `b8f00161`, is caught by the new case, a key's body with a `*` put in.
- `review1.md` and `review1-probes/`: the review as its subagent wrote it, and its probes and plants as it left them.
- `format.log`, `lint.log`, `typecheck.log`, `copy-lint.log`, `unit.log` (110 files, 2,039 tests), `guards.log`: `python3 tools/ci/ci_steps.py <step>`, all passed.
