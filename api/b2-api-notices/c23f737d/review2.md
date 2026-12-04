**Counts: must-fix 0, should-fix 1, nits 3.**

Review of `19ac1bcd` ("the review's fixes"), PR #186 `api/b2-api-notices`. This is the second and last round. I read the whole PR (`git diff origin/main...19ac1bcd`) for context. I formed my own view first and read round 1 (`review1.md`) only afterwards. Node 26.13.1, local PostgreSQL 16.15. I planted each mistake in `/home/user/Tadayo` and restored it straight after with a trap and `git diff --quiet`. `git status --short` is clean at the end. Scripts and probes are in `/tmp/claude-0/-home-user/9ca8d668-d4fe-50df-8373-630646f606e4/scratchpad/p14/notices/r2/`.

---

## Should-fix

### F1. `console.dir` and `console.dirxml` print a notice past every spy in the database test

- **Where:**
  - `tests/src/db/connection.test.ts:80`: the list of spied methods is `log`, `info`, `warn`, `error`, `debug`.
  - The claim at `tests/src/db/connection.test.ts:74-75`: "Nor does another console method, `process.stdout` or `process.stderr` print it".
  - `docs/plans/api-b2-api-notices.md:68-75` (section 5): its list of what the tests don't hold leaves these two out.
- **Failure scenario:**
  - Someone writes `onnotice: (notice) => console.dir(notice)`, or `onnotice: console.dir.bind(console)`. `console.dir` is the usual way to print an object, and as likely as B13's bound `console.warn`, which the PR does plant.
  - Every test passes:
    - R1: `console.dir` planted in the API gives 9/9 on the API's unit test and 5/5 on the database test.
    - The same planted in the worker gives 4/4 and 5/5.
    - R10: `console.dir.bind(console)` planted in the API gives 9/9 and 5/5.
  - In production, Node's `console.dir` writes the whole notice object to stdout (message, detail, where), past pino. That is the T52 leak this PR closes.
- **Why the spies miss it:**
  - In vitest's worker, `console` is a `Console` instance on vitest's own stream. My probe found `console._stdout !== process.stdout`, and `console.dir(...)` made 0 calls to `process.stdout.write`. So the `process.stdout` and `process.stderr` spies never back up a console method.
  - Node's `dir` writes through the Console's internal writer, not through `this.log`.
  - `dirxml` is Node's original `log` function, not a call through the spied property.
  - A probe of the other methods with the same seven spies: `table`, `trace`, `group`, `groupCollapsed`, `count`, `timeLog`, `timeEnd` and `assert` were all seen. Only `dir` and `dirxml` got through.
- **Suggested fix:**
  - Add `"dir"` and `"dirxml"` to the spied methods at line 80.
  - If that isn't done, list both in the comment at lines 74-75 and in the plan's section 5 as not held.
- **Fix checked:**
  - With `"dir"` added to the list, the worker plant fails "…, through the worker's".
  - The fixed code still passes 5/5.
  - `tsc -p tests/tsconfig.json --noEmit` is clean.
  - The file was restored afterwards.

## Nits

### F2. The control's comment credits the control with what the raised `INFO` actually guarantees

- **Where:** `tests/src/db/connection.test.ts:49`: "Without it, a session that asks for fewer notices would make the tests below pass with nothing sent."
- **What's wrong:**
  - `RAISED` includes `RAISE INFO`, and Postgres sends an `INFO` to the client whatever `client_min_messages` says. So even without the control, a session that asks for fewer notices still gets the `INFO`, and the two service tests are not vacuous. Checked:
    - A plain client with `client_min_messages=error` saw `["INFO"]`; with `warning` it saw `["WARNING","INFO"]`.
    - R8: the API's `connect` with `connection: { client_min_messages: 'error' }` and no `onnotice` fails both the unit test and the database test.
    - With `?client_min_messages=error` on `DATABASE_URL`, the control fails, which is right. The two service tests pass, also right: nothing was printed, and the `INFO` did arrive.
  - What the control really does: it holds the environment to delivering all three severities, so the `NOTICE` and `WARNING` paths are exercised too, and `RAISED` stays as described. Lines 41-42 of the plan already credit the `INFO` correctly; the comment contradicts the plan.
- **Suggested fix:** reword it, for example "Without it, a session that asks for fewer notices would leave the tests below with the info alone."

### F3. The journal's correction gives the wrong number of migrations

- **Where:** `docs/JOURNAL.md:2058`, the "Why" of the entry stamped 2026-12-04 16:19 UTC: "`db/bootstrap.sql` and nine migrations raise exceptions".
- **What's wrong:**
  - Nineteen migrations contain `RAISE EXCEPTION`: 0002 to 0017 and 0019 to 0021.
  - `git grep -lE "RAISE EXCEPTION" 19ac1bcd -- db/migrations | wc -l` gives 19, and so does the same command at `48bc832`.
  - The "nine" came from round 1's N1, which miscounted.
- **Suggested fix:** the log is append-only, so say "nineteen" in the next entry.

### F4. B9 and B10 are called "the `ops` scripts' own filter", but they aren't quite that filter

- **Where:** `docs/plans/api-b2-api-notices.md:56-57` and the journal entry's "Why" ("the `ops` scripts already filter notices by keeping warnings … that filter in `connect` passed every test … here B9 and B10").
- **What's wrong:**
  - `tools/ops/src/output.ts:65` `noticeLine` drops `NOTICE`, `DEBUG` and `LOG`.
  - B9 and B10 drop `NOTICE` alone.
  - Nothing is untested because of this. R9, the exact `noticeLine` filter planted in the API, fails both the unit test and the database test ("…, through the API's").
- **Suggested fix:** "a filter like the `ops` scripts' own", or plant the exact filter.

---

## Checked and sound

### postgres.js 3.4.9 (`node_modules/.pnpm/postgres@3.4.9`)

- ESM `import` resolves to `src/index.js`.
- `src/connection.js:915-918` `NoticeResponse` is `onnotice ? onnotice(parseError(x)) : console.log(parseError(x))`. `cjs/src/connection.js` is the same.
- `console` is looked up when the notice arrives, so the spies see it.
- `index.js:491` passes `onnotice: o.onnotice` through, so no URL key or `PG*` variable can set it.
- `severity` is the non-localized `V` field (`connection.js:33`), so the control's exact match doesn't depend on `lc_messages`.
- The other `console` calls in postgres.js print no row content: Unknown Message and Unknown Auth print a byte or code, and the `timeout` deprecation is a fixed string.

### Postgres

- `INFO` is always sent. Verified on 16.15, as above.
- `ci` runs `postgres:17.11` (`.github/workflows/ci.yml:62`). The rule there is the same (`elog.c` `should_output_to_client`: `elevel >= client_min_messages || elevel == INFO`). I did not run 17 myself; `ci` is the authority.
- The severities the unit tests hand over are exactly the ones Postgres sends as notices: `NOTICE`, `WARNING`, `INFO`, `LOG` and `DEBUG` (DEBUG1 to DEBUG5 are all sent as `DEBUG`).

### Tests first, and after the fix

- With `main`'s `services/api/src/connection.ts`:
  - the API's unit test fails 1 test of 9;
  - the database test fails 1 of 5 ("…, through the API's"); the worker's test and the control pass.
- With the fix: 9/9, 4/4 and 5/5.
- These were my own runs, and they match `tests-first.log` and `after.log`.

### Not vacuous

- B1, B5, B11 and R8 (no `onnotice` in a service) are each caught by the database test. That shows the services' own clients receive the notice and would print it.
- The unit tests call the handler directly, with `console.log` already spied.

### Spy and restore order

- In every test the spies go in before `connect`.
- `connect` runs inside the `try`, so a throw restores the spies and `sql?.end()` does nothing.
- On the success path, the database test ends the client and waits for a 20 ms timer, all inside the spied window.
- The `expect(url)` guard comes before any spy.

### Flakiness

- vitest's console output doesn't go through `process.stdout` (probe above), so vitest's own reporting can't trip the stdout and stderr spies.
- `vitest.db.config.ts` has `fileParallelism: false`, and tests within a file run one after another.
- The 20 ms wait only limits how late a print can be caught. It doesn't decide pass or fail on the fixed code.
- Runs: five in a row in the evidence, plus four of my own, all green.

### My other planted mistakes

- Caught by the database test: `console.trace`, `console.table`, `console.assert(false, …)` and `process.emitWarning`.
- Caught by both the unit test and the database test: the exact `noticeLine` filter (R9), and `client_min_messages=error` with no `onnotice` (R8).

### Evidence (`api/b2-api-notices/19ac1bcd/`)

- The five hash prefixes in the headers match the files at `19ac1bcd`.
- `main`'s `connection.ts` is `a7a97f1854a0`.
- B1 to B13 in `breakages.log` and B9 to B13 in `breakages-before.log` read as the journal says.
- `unit.log`: 2+3+38+26+26+15 = 110 files and 47+254+569+513+451+204 = 2,038 tests.
- `db-tests.log`: 57 files and 1,066 tests (one more than the first commit: the control).

### Records

- Step 11 (z) (16) agrees between the plan and block 1.2.
- The new paragraph in block 1.2, the T52 audit row and table 4.1's row #186 match the code and the test names.
- "Not verified: `ci` at this commit" is honest. I did not query GitHub.

### Scope

- The only postgres.js clients in non-test code under `services/api/src` and `services/worker/src` are the two `connect` functions. Both give `onnotice: () => undefined`.
- `transportOptions` returns `{}` or `{ ssl }` (`packages/domain/src/db/ssl.ts:119`), so it can't override `onnotice`.
- `services/api/src/connection.ts` is unchanged since `d1b3ccff`.

---

## Round 1's findings

- **S1:** fixed. Both unit tests hand over all five severities, and the database test raises `NOTICE`, `WARNING` and `INFO`. B9 and B10, and my R9, are caught by both. The plan's section 5 is corrected.
- **S2:** fixed. `RAISE INFO`, which Postgres always sends, is raised, and the control requires all three severities. F2 is only about how the control's comment credits it.
- **N1:** partly. The correction is made with the plan's accurate wording, but its "nine migrations" should be nineteen (F3).
- **N2:** fixed. The README and the journal now say the cache was off only for `runs.sh`'s runs, and that the `ci_steps.py` logs use `ci`'s cache. The hash headers now hold all five files, and they match the commit.
- **N3:** fixed. The plan's line 3 now says step 11 (z) (16).
- **N4:** fixed. All three tests build the client inside the `try` and end it with `sql?.end()`.
- **N5:** fixed. The database test ends the client and waits for a timer before it asserts, and B12 is caught.
- **N6:** fixed as raised. The comment names `process.stdout` and `process.stderr`, and says a `node:fs` write to descriptor 1 or 2 isn't seen. But "another console method" in the same sentence still overclaims (F1).
