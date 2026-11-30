# Gate A: the api lane's half, at `a831ddb`

Branch `api/b2-gate-a-half` at `a831ddb`, PR #170 (the plan: `docs/plans/api-b2-gate-a-half.md` on the branch). Gate A is a joint gate: this is the api lane's half of its report, and the lane that finishes second puts both halves in one PDF under `gates/` (`docs/MILESTONES.md`, "Lanes", "Joint gates"). It replaces the half at `api/b2-gate-a-half/ef8038d/`, made before round 1 of the PR's review.

- `gate-a-api-half.pdf`: the half, to read on a phone (A4 landscape). `gate-a-api-half.md` is its source and `gate-a-api-half.html` the page the PDF was printed from.
- `zone-table.md`: section 2's table as `scripts/zone_table.py` printed it: the 23 rows of `ZONE_TABLE` (`packages/domain/src/time/testing.ts`), each day's 7 AM and 1 AM in the club's zone and in UTC, the day's length, and the tests each row passed in `ci`'s run. The script also works out each row's 7 AM and 1 AM again from its date and zone alone with Python's zone data, independently of the time module, and its last line says whether every row agrees.
- `club-routes.md`: section 3's report as `scripts/club_routes.py` printed it: B1's 14 and B2's 5 club routes with how many times the privacy matrix's run asked each and what it answered, each route's row in `tests/src/privacy/rows.ts`, the other routes the same run asked, and the 13 roles' results.

## What they were printed from

`ci` run 46468930072 at `a831ddb`, all green (https://github.com/beurni2/tadayo/actions/runs/46468930072):

- `logs/ci-node.log`: the `node` job's log (job 142025176991). The time module's `civil.test.ts` passed in its `unit` step.
- `logs/ci-postgres.log`: the `postgres` job's log (job 142025176986). `tests/src/db/zone-days.test.ts` and `home-days.test.ts` passed in its `db-tests` step; the privacy matrix ran in its `privacy` step, where `matrix.test.ts`' test "the API's log, at production's level" printed the run's requests by operation and status (`requestsByOperation`).

## How to print them again

From a checkout of the branch at `a831ddb` (`<repo>`), with Node 26, `pnpm install`, pandoc and Playwright's Chromium:

```
python3 -I scripts/zone_table.py <repo> logs/ci-node.log logs/ci-postgres.log
python3 -I scripts/club_routes.py <repo> logs/ci-postgres.log
python3 -I scripts/half.py <repo> a831ddb 46468930072 logs/ci-node.log logs/ci-postgres.log breakages/breakages.log <out>
```

`club_routes.py` runs `club_rows.ts` with Node from `<repo>/tests` to read each route's row. `half.py` fills `half.template.md` with the two prints, turns it into HTML with pandoc and `half.css`, and prints the PDF with `pdf.cjs`. It writes nothing unless the logs still show what the template's own sentences say: neither print holds a FAILED, a NOT FOUND or a NO; the run's only 5xx answers are `getHome`'s six 500s (section 3); and `breakages/breakages.log` shows each planted mistake caught by exactly the zones section 2 names, the New York one passing every other suite, and the tree restored after each.

## The three planted mistakes (`breakages/`)

`breakages.py <repo> <name|all> [--unit|--full|--every]` changes one product file, runs `zone-days.test.ts`, and restores the file with `git checkout`, then checks the tree is clean. With `--unit` it also runs the domain's unit tests; with `--every`, every other suite `ci` runs on the backend: every other database test file, the privacy suite (as `ci_steps.py privacy` runs it) and every package's unit tests (as `ci_steps.py unit` runs them). It runs on a Postgres made like `ci`'s, on a fresh cluster (`python3 tools/ci/ci_steps.py db-bootstrap`).

`breakages.log` is what `half.py` reads: `new-york-zone`'s section from `breakages-run2.log` and the other two mistakes' sections from `breakages-run1.log`, each run on the working tree that became `a831ddb`, with the same test and product files, on a fresh cluster (on 2026-11-30, the first from 15:46 to 16:15 UTC, the second from 16:29 to 16:59 UTC, with nothing else running). Its first lines say which section came from which run. Both runs' whole output is beside it.

- `new-york-zone` (`--every`): `makeDays` makes every club's days in New York's time zone, whatever the club's own. `zone-days` fails the five other zones' tests, while every other suite passes: the 56 other database test files (1,051 tests), the privacy suite (18 files, 555 tests) and every package's unit tests (`apps/web` 47, `packages/contracts` 254, `packages/domain` 569, `tools/ops` 513, `services/api` 450, `services/worker` 198). The new test is the only one that holds the calendar to the club's own zone.

  In the first run, the privacy suite failed with this mistake: its test "answers the author as its account and its row say, and leaks nothing the scanner can find" failed after 101 seconds, and nine tests that read what the role tests leave behind (eight tables' counts, which say they fail when a role's test failed before storing its table, and the API's log after every cell) failed after it. The script kept only each failing test's name, not its message, so the cause isn't known. That test can't reach the changed line: the mistake changes `makeDays` (`packages/domain/src/schedule/make-days.ts`), which only the worker's generation pass and the matrix's pick test call, and the pick test's club is in New York, where the mistake changes nothing. The same test passed alone with the mistake twice, once on a cluster the other database files had just run on, and the whole second run passed every suite. The privacy suite is green in `ci` at this commit.
- `close-plus-18` (`--unit`): the generator closes a day at its 7 AM plus 18 hours. `zone-days` fails Santiago's test (4 April lasts 19 hours, 5 September 17); the domain's `generate.test.ts` fails too.
- `later-1am` (`--unit`): the generator takes the later of the two 1 AMs on a night the clocks go back. `zone-days` fails London's, New York's and Troll's tests; `generate.test.ts` fails two.

The cluster's startup check prints a harmless warning that it has no `postgres` role before `db-bootstrap` makes one. The passwords in `tools/ci/ci_steps.py` are `ci`'s local, CI-only ones. No secret and no personal data is in these files.
