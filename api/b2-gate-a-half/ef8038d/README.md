# Gate A: the api lane's half, at `ef8038d`

Branch `api/b2-gate-a-half` at `ef8038d` (the plan: `docs/plans/api-b2-gate-a-half.md` on the branch). Gate A is a joint gate: this is the api lane's half of its report, and the lane that finishes second puts both halves in one PDF under `gates/` (`docs/MILESTONES.md`, "Lanes", "Joint gates").

- `gate-a-api-half.pdf`: the half, to read on a phone (A4 landscape, 12 pages). `gate-a-api-half.md` is its source and `gate-a-api-half.html` the page the PDF was printed from.
- `zone-table.md`: section 2's table as `scripts/zone_table.py` printed it: the 23 rows of `ZONE_TABLE` (`packages/domain/src/time/testing.ts`), each day's 7 AM and 1 AM in the club's zone and in UTC, read back from the row's instants with Python's own zone data, the day's length, and the three tests each row passed in `ci`'s run.
- `club-routes.md`: section 3's report as `scripts/club_routes.py` printed it: B1's 14 and B2's 5 club routes with how many times the privacy matrix's run asked each and what it answered, each route's row in `tests/src/privacy/rows.ts`, the other routes the same run asked, and the 13 roles' results.

## What they were printed from

`ci` run 46446699057 at `ef8038d`, all green (https://github.com/beurni2/tadayo/actions/runs/46446699057):

- `logs/ci-node.log`: the `node` job's log (job 141945922840). The time module's `civil.test.ts` passed in its `unit` step.
- `logs/ci-postgres.log`: the `postgres` job's log (job 141945922588). `tests/src/db/zone-days.test.ts` (7 tests) and `home-days.test.ts` passed in its `db-tests` step; the privacy matrix ran in its `privacy` step, where `matrix.test.ts`' test "the API's log, at production's level" printed the run's requests by operation and status (`requestsByOperation`, new in this branch).

## How to print them again

From a checkout of the branch at `ef8038d` (`<repo>`), with Node 26, `pnpm install`, pandoc and Playwright's Chromium:

```
python3 -I scripts/zone_table.py <repo> logs/ci-node.log logs/ci-postgres.log
python3 -I scripts/club_routes.py <repo> logs/ci-postgres.log
python3 -I scripts/half.py <repo> ef8038d 46446699057 logs/ci-node.log logs/ci-postgres.log <out>
```

`club_routes.py` runs `club_rows.ts` with Node from `<repo>/tests` to read each route's row. `half.py` fills `half.template.md` with the two prints, turns it into HTML with pandoc and `half.css`, and prints the PDF with `pdf.cjs`. A zone row or a role without a passing result in the logs is printed as NOT FOUND or FAILED; none was.

## The three planted mistakes (`breakages/`)

`breakages.py <repo> <name|all> [--full|--unit]` changes one product file, runs `zone-days.test.ts` (with `--full`, also every other database test and the domain's unit tests; with `--unit`, the domain's unit tests), and restores the file with `git checkout`, then checks the tree is clean. It runs on a Postgres made like `ci`'s (`python3 tools/ci/ci_steps.py db-bootstrap` after Supabase's roles).

- `close-plus-18`: the generator closes a day at its 7 AM plus 18 hours. `zone-days` fails Santiago's test (4 April lasts 19 hours, 5 September 17); the domain's `generate.test.ts` fails too. (`breakage-pure.log`)
- `later-1am`: the generator takes the later of the two 1 AMs on a night the clocks go back. `zone-days` fails London's, New York's and Troll's tests; `generate.test.ts` fails two. (`breakage-pure.log`)
- `new-york-zone`: `makeDays` makes every club's days in New York's time zone, whatever the club's own. `zone-days` fails the five other zones' tests, while the 56 other database test files (1,051 tests) and the domain's 38 unit test files (569 tests) all pass: the new test is the only one that holds the calendar to the club's own zone. `breakage-nyz-full-head.log` is the run at `ef8038d` on a fresh Postgres 16 (its first two lines are the startup check's harmless warning that the cluster has no `postgres` role); `breakage-nyz-full.log` is the same run earlier on the working tree, before a lint fix to the test's Sunday guard.

`breakage-pure.log` was run at 15:06 UTC on 2026-11-30 on the working tree just before the commit `ef8038d`, with the same test and product files. Each run ends with "restored: clean".

The passwords in `tools/ci/ci_steps.py` are `ci`'s local, CI-only ones. No secret and no personal data is in these files.
