# Gate A: the api lane's half, at `1ea5121`

Branch `api/b2-gate-a-half` at `1ea5121`, PR #170 (the plan: `docs/plans/api-b2-gate-a-half.md` on the branch). Gate A is a joint gate: this is the api lane's half of its report, and the lane that finishes second puts both halves in one PDF under `gates/` (`docs/MILESTONES.md`, "Lanes", "Joint gates"). It replaces the halves at `api/b2-gate-a-half/a831ddb/` (before round 2 of the PR's review) and `api/b2-gate-a-half/ef8038d/` (before round 1).

- `gate-a-api-half.pdf`: the half, to read on a phone (A4 landscape). `gate-a-api-half.md` is its source and `gate-a-api-half.html` the page the PDF was printed from.
- `zone-table.md`: section 2's table as `scripts/zone_table.py` printed it: the 23 rows of `ZONE_TABLE` (`packages/domain/src/time/testing.ts`), each day's 7 AM and 1 AM in the club's zone and in UTC, the day's length, and the tests each row passed in `ci`'s run. The script also works out each row's 7 AM and 1 AM again from its date and zone alone with Python's zone data, independently of the time module, and its last line says whether every row agrees.
- `club-routes.md`: section 3's report as `scripts/club_routes.py` printed it: B1's 14 and B2's 5 club routes with how many times the privacy matrix's run asked each and what it answered, each route's row in `tests/src/privacy/rows.ts`, the other routes the same run asked, and the 13 roles' results.

## What they were printed from

`ci` run 46480466423 at `1ea5121`, all green (https://github.com/beurni2/tadayo/actions/runs/46480466423):

- `logs/ci-node.log`: the `node` job's log (job 142066076443). The time module's `civil.test.ts` passed in its `unit` step.
- `logs/ci-postgres.log`: the `postgres` job's log (job 142066076563). `tests/src/db/zone-days.test.ts` and `home-days.test.ts` passed in its `db-tests` step; the privacy matrix ran in its `privacy` step, where `matrix.test.ts`' test "the API's log, at production's level" printed the run's requests by operation and status (`requestsByOperation`).

## How to print them again

From a checkout of the branch at `1ea5121` (`<repo>`), with Node 26, `pnpm install`, pandoc and Playwright's Chromium:

```
python3 -I scripts/zone_table.py <repo> logs/ci-node.log logs/ci-postgres.log
python3 -I scripts/club_routes.py <repo> logs/ci-postgres.log
python3 -I scripts/half.py <repo> 1ea5121 46480466423 logs/ci-node.log logs/ci-postgres.log breakages/breakages.log <out>
```

`club_routes.py` runs `club_rows.ts` with Node from `<repo>/tests` to read each route's row. `half.py` fills `half.template.md` with the two prints, turns it into HTML with pandoc and `half.css`, and prints the PDF with `pdf.cjs`. It writes nothing unless the logs still show what the template's own sentences say: `<repo>` is at the commit named and both job logs name it; `club_routes.py` finds every one of the matrix's 13 roles (`tests/src/matrix.ts` `ROLES`) with its cells and a passing test, the privacy step's totals with nothing failed and no failing test line, and each of the 19 club routes asked, or refuses; neither print holds a FAILED, a NOT FOUND or a NO; the run's only 5xx answers are `getHome`'s six 500s (section 3); and `breakages/breakages.log` names a commit whose files outside `docs/` are the report's commit's, with each planted mistake caught by exactly the zones section 2 names, the New York one passing every other suite, and nothing outside `docs/` left changed after each mistake's restore.

## The three planted mistakes (`breakages/`)

`breakages.py <repo> <name|all> [--unit|--full|--every|--gate]` changes one product file, runs `zone-days.test.ts`, and restores the file with `git checkout`. With `--unit` it also runs the domain's unit tests; with `--every`, every other suite `ci` runs on the backend: every other database test file, the privacy suite (as `ci_steps.py privacy` runs it) and every package's unit tests (as `ci_steps.py unit` runs them); with `--gate`, `--every` for `new-york-zone` and `--unit` for the other two. It prints first the tree it runs on (HEAD, and whether anything outside `docs/` differs from it), the time and the machine's load average; then one line per suite; after each mistake's restore, whether anything outside `docs/` differs from HEAD; and last the time and load again. It runs on a Postgres made like `ci`'s, on a fresh cluster (`python3 tools/ci/ci_steps.py db-bootstrap`).

`breakages.log` is what `half.py` reads: `breakages.py <repo> all --gate`, on 2026-11-30 from 17:35 to 18:04 UTC, on a fresh cluster, at `a831ddb` with nothing outside `docs/` changed. `1ea5121` differs from `a831ddb` only in `docs/` (its records), which `half.py` checks with `git diff` before it prints. The load average was 0.03 when it started and 1.37 when it finished, on 4 CPUs; meanwhile the session ran nothing else but the report's own scripts against saved logs (`club_routes.py` runs `club_rows.ts` with Node) and edits to `docs/`.

- `new-york-zone`: `makeDays` makes every club's days in New York's time zone, whatever the club's own. `zone-days` fails the five other zones' tests, while every other suite passes: the 56 other database test files (1,051 tests), the privacy suite (18 files, 555 tests) and every package's unit tests (`apps/web` 47, `packages/contracts` 254, `packages/domain` 569, `tools/ops` 513, `services/api` 450, `services/worker` 198). The new test is the only one that holds the calendar to the club's own zone.
- `close-plus-18`: the generator closes a day at its 7 AM plus 18 hours. `zone-days` fails Santiago's test (4 April lasts 19 hours, 5 September 17); the domain's `generate.test.ts` fails its Santiago test too.
- `later-1am`: the generator takes the later of the two 1 AMs on a night the clocks go back. `zone-days` fails London's, New York's and Troll's tests; `generate.test.ts` fails its New York and London autumn tests.

### Earlier runs, kept for the record

The same three mistakes ran twice before, on the working tree that became `a831ddb`, before `breakages.py` printed the tree and the load (each run's first line says what it ran on, in words):

- `breakages-run1.log` (15:46 to 16:15 UTC): `new-york-zone` against every suite, then the other two with the domain's unit tests. With `new-york-zone`, the privacy suite failed: its test "answers the author as its account and its row say, and leaks nothing the scanner can find" failed after 101 seconds, and nine tests that read what the role tests leave behind (eight tables' counts, which say they fail when a role's test failed before storing its table, and the API's log after every cell) failed after it. The script kept only each failing test's name, not its message, so the cause isn't known. That test can't reach the changed line: the mistake changes `makeDays` (`packages/domain/src/schedule/make-days.ts`), which only the worker's generation pass and the matrix's pick test call, and the pick test's club is in New York, where the mistake changes nothing. The session's own work during that run, as its files show, was a few short Python scripts in the run's first six minutes (the zone table's planted checks, a dry run of the records script) and an edit to the plan; no other test or database run.
- `breakages-run2.log` (16:29 to 16:59 UTC): `new-york-zone` against every suite again, on a fresh cluster with nothing else running: every suite passed but `zone-days`.
- `privacy-author-alone-*.log`: the privacy suite's author test run alone (`vitest -t`), in the session between those two runs: once on the clean tree (`-clean`, 86 seconds), and twice with the New York mistake (`-nyz`, 82 seconds; `-nyz-after-db`, 95 seconds, on a cluster the other database files had just run on). Each passed. Their output shows only "1 passed | 29 skipped"; which test ran and whether the mistake was in are the session's command, not in the logs.

The cluster's startup check prints a harmless warning that it has no `postgres` role before `db-bootstrap` makes one. The passwords in `tools/ci/ci_steps.py` are `ci`'s local, CI-only ones. No secret and no personal data is in these files.
