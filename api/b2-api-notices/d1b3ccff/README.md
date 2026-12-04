# api/b2-api-notices at d1b3ccff

The first commit of `api/b2-api-notices` (plan `docs/plans/api-b2-api-notices.md` on the branch): `services/api/src/connection.ts` `connect` gives postgres.js `onnotice: () => undefined`, as the worker's connection does, so a notice Postgres sends, which can quote a row's values, is dropped rather than printed whole with `console.log` past pino (T52). The narrow check of `16cd43e` (PR #176's fifth commit) found it, finding 4.

Every run used Node 26.13.1 and passed `--fsModuleCache=false`; the database runs used a local Postgres 16 made like `ci`'s service (superuser `supabase_admin`) and bootstrapped with `python3 tools/ci/ci_steps.py db-bootstrap`. Each log's header holds the files' sha256 prefixes.

- `runs.sh`: the script that made the three logs below, run from the repository root before the commit.
- `tests-first.log`: `main`'s `services/api/src/connection.ts` (`48bc832`) with this commit's tests: the API's connection test, 1 of 9 failed (the notice test); the database test `tests/src/db/connection.test.ts`, 1 of 4 failed ("prints nothing when Postgres sends a notice quoting a value, through the API's"), the worker's passing.
- `after.log`: this commit's files, five runs in a row of the API's connection test (9 passed), the worker's (4) and the database test (4).
- `breakages.log`: eight planted mistakes, each alone, the two connection files restored and their hashes checked after each: B1 the API's `onnotice` removed; B2 it is `console.log`; B3 it calls `console.error`; B4 a later spread sets it to `undefined`; B5 the worker's removed; B6 it calls `console.warn`; B7 it is `console.log`; B8 the API's writes the notice's message to stderr. All caught; each line names the tests that failed.
- `b7-before.log`: the worker's `onnotice` set to `console.log` against `main`'s worker test, which spied after building its client: 4 passed, the gap this commit's test closes by spying first.
- `format.log`, `lint.log`, `typecheck.log`, `copy-lint.log`, `unit.log` (110 files, 2,038 tests), `db-tests.log` (57 files, 1,065 tests): `python3 tools/ci/ci_steps.py <step>` on the tree before the commit, all passed. `guards.log`: `ci_steps.py guards` after the commit (guard 1, `journal_check.py --branch`, the ratchet), passed.
