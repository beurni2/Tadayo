# Review of PR #186 (`api/b2-api-notices`) at `d1b3ccff`, against `main` at `48bc8326`

Independent review at privacy and security depth. The reviewer had not seen this work before. Everything below was run in a detached worktree at `/home/user/review186`. Its `tests`, `services/api` and `services/worker` `node_modules` were rebuilt so that `@tadayo/*` resolves into the worktree and not into `/home/user/Tadayo`; that matters for the planted mistakes. Node 26.13.1, and `--fsModuleCache=false` on every vitest run.

**Counts: must-fix 0, should-fix 2, nits 7.**

The fix is correct and complete for the API's production client. Its tests fail on `main` and pass at `d1b3ccff`. The two should-fix findings are about what the tests prove, not about the code.

Note: during the review, the PR's head moved to `3df8b1fc`, "Merge main (22d62a1, PR #185) into api/b2-api-notices". `ci` on `d1b3ccff` (run 47368807257) ended `cancelled`, with its `postgres` job cancelled, so nothing is known of `ci` at the reviewed commit. `3df8b1fc` was glanced at for the records only (see R5) and was not reviewed.

---

## Must-fix

None.

## Should-fix

### S1. The tests check only severity `NOTICE`, so a filter that prints warnings passes every test

- **Where:**
  - `tests/src/db/connection.test.ts:62`, which runs only `RAISE NOTICE`.
  - `services/api/src/connection.test.ts:53` and `services/worker/src/connection.test.ts:41`, which call `onnotice({ severity: "NOTICE", … })` only.
  - The claim in `docs/plans/api-b2-api-notices.md` section 5, repeated in the journal entry's "Decisions and questions" and in the PR's "Risks": what the tests miss "takes a deliberate change… the one ordinary form, no `onnotice`, is caught".
- **Failure scenario:**
  - The repository already has an ordinary way to filter notices: keep warnings, drop routine notices. `tools/ops/src/output.ts` `noticeLine` does it, and so does `tools/ops/src/migrate-cli.ts`, whose comment reads "Postgres's warnings are shown, its routine notices… aren't".
  - Someone copies that pattern into `connect`: `onnotice: (n) => { if (n.severity !== "NOTICE") console.log(n.message) }`.
  - Planted in the API (M1) and in the worker (M2), it passes all three test files: API unit 9/9, worker unit 4/4, database 4/4.
  - In production, a `RAISE WARNING` or `RAISE INFO` from a later migration's function, or one of Postgres's own warnings, then prints its message whole to stdout, past pino. That is the T52 leak this PR closes. `RAISE INFO` reaches the client whatever `client_min_messages` says.
  - This is not a deliberate-looking change. It is the house pattern, so the plan's section 5 overstates what the tests cover.
- **Suggested fix:**
  - In the database test, raise all three severities: `DO $$ BEGIN RAISE NOTICE 'mem_secret''s day'; RAISE WARNING 'mem_secret''s day'; RAISE INFO 'mem_secret''s day'; END $$`.
  - In both unit tests, call `onnotice` once each for `NOTICE`, `WARNING`, `INFO`, `LOG` and `DEBUG`.
  - Correct section 5 of the plan, and say so in the next journal entry.
- **Fix checked:** with only the WARNING and INFO lines added to the database test, M1 fails ("log … called 2 times"). On the head, the test still passes 4/4.

### S2. The database test has no positive control, so it passes without testing anything if no notice arrives

- **Where:** `tests/src/db/connection.test.ts:59-64`.
- **Failure scenario:**
  - The test proves that nothing was printed. It never proves that a notice reached the client.
  - The server sends a `NOTICE` only while the session's `client_min_messages` is `notice` or lower. Several things could raise it:
    - a role or database default, such as `ALTER ROLE tadayo_app SET client_min_messages = warning`, the obvious way to quiet "already exists, skipping" notices in migrations;
    - a startup parameter in `DATABASE_URL` (postgres.js passes unknown query keys as startup parameters);
    - a later edit of the `DO` statement.
  - Any of these makes both the API's and the worker's tests pass with `main`'s broken `connect`.
  - Demonstrated: `main`'s `services/api/src/connection.ts`, with `SET LOCAL client_min_messages = warning` added before the `DO`, gives 4 of 4 passed. Without that line, the same code fails.
- **Suggested fix:**
  - Raise `INFO` too, as S1 suggests. Postgres always sends `INFO` to the client; checked: with `SET LOCAL client_min_messages = error`, only the `INFO` arrived.
  - Add a control. Run the same statement on a plain `postgres(url, { max: 1, onnotice: (n) => seen.push(n.severity) })` and assert that `seen` holds the expected severities. That proves the server sent what the services' clients are tested against.

## Nits

### N1. Journal entry: "no `RAISE` in `db/`, `services/` or `packages/`" is false as written

- **Where:** `docs/JOURNAL.md:2058`, the "Why" of the entry stamped 2026-12-04 15:47 UTC.
- **Problem:**
  - `db/bootstrap.sql:62` and nine migrations contain `RAISE EXCEPTION`, for example `db/migrations/0005_schedules_and_days.sql:101`. Those are errors, not notices.
  - The plan's wording is the accurate one: no `RAISE NOTICE`, `RAISE WARNING` or `RAISE INFO`.
  - Smaller: "no `IF NOT EXISTS` in … `packages/domain/src`" has one hit, in a test file's string (`packages/domain/src/authorization/one-module.test.ts:72`). That is harmless, because the claim is about code the API runs.
- **Fix:** the log is append-only, so correct it in the next entry, using the plan's wording.

### N2. The evidence README and the journal overstate how the local `ci_steps.py` runs were made

- **Where:** `api/b2-api-notices/d1b3ccff/README.md` on `evidence`, and the journal entry's "Verified".
- **Problem:**
  - The README says: "Every run used Node 26.13.1 and passed `--fsModuleCache=false`" and "Each log's header holds the files' sha256 prefixes".
  - `unit.log` and `db-tests.log` show `pnpm -r run test` → `vitest run`, without the flag. vitest 5.0.5 defaults `fsModuleCache` to `true` (`resolved.fsModuleCache ??= true`). `/home/user/Tadayo/node_modules/.vitest-cache` was written between 15:40 and 15:46 UTC today, which fits those runs.
  - Seven of the eleven logs (`format`, `lint`, `typecheck`, `copy-lint`, `unit`, `db-tests`, `guards`) have no hash header.
  - The hash headers of `tests-first.log`, `after.log` and `breakages.log` leave out `services/worker/src/connection.test.ts`, which this commit changed. Its hash at the head is `42d1cee535fe`.
  - The journal's "Node 26.13.1, vitest's module cache off" reads as if it covered the `ci_steps.py` runs too.
  - The targeted runs and the planted mistakes did use the flag (`runs.sh`). The four hashes that are given match the head: `323edec5f264`, `aae7bfa42d1e`, `8649ad5f4fc9`, `69497d6f5392`.
- **Fix:** say which runs had the cache off, and add the worker test's hash.

### N3. The plan gives the wrong step number

- **Where:** `docs/plans/api-b2-api-notices.md:3`.
- **Problem:** the plan says "Step 11 (z) (15)". The journal's state block and the entry's "Next" both say step 11 (z) (16). On this branch, (15) is PR #185.
- **Fix:** change it to (16).

### N4. If `connect` throws, the spies are left in place

- **Where:**
  - `tests/src/db/connection.test.ts:59`;
  - `services/api/src/connection.test.ts:49`;
  - `services/worker/src/connection.test.ts:38`.
- **Problem:**
  - In all three tests the spies go in before `connect(...)`, which is right. But `connect` runs outside the `try`.
  - postgres.js throws synchronously for a malformed URL (`parseUrl`'s `new URL`) or an unsupported `target_session_attrs`.
  - Then `console.*` and `process.stdout/stderr.write` stay mocked for the rest of the file. For example, a bad `DATABASE_URL` in a local run would swallow every later diagnostic.
- **Fix:** `let sql; try { sql = connect(url); … } finally { restore; await sql?.end(); }`.

### N5. A print that comes after the `begin` resolves is not caught

- **Where:** `tests/src/db/connection.test.ts:64`.
- **Problem:**
  - The test asserts right after `begin` resolves.
  - A planted `onnotice: (n) => void setTimeout(() => console.log(n.message), 0)` (M9) passes all three files. It prints after the spies are restored.
  - This is unlikely in practice. An async logger behaves the same way, though.
- **Fix:** before asserting, run `await sql.end()` inside the spied window, or wait one timer turn.

### N6. The database test's comment claims more than the test checks

- **Where:** `tests/src/db/connection.test.ts:45-50`.
- **Problem:**
  - The comment says: "Neither another console method nor a write to stdout or stderr prints it either".
  - A write to file descriptor 1 or 2 through `node:fs` is not seen. pino's default sonic-boom destination writes that way. A planted `writeSync(1, …)` (M8) passes.
  - The plan's section 5 says this correctly; the comment does not.
- **Fix:** say "through `process.stdout` or `process.stderr`".

### N7. Outside this PR, for the record: `tools/ops` prints the messages of warnings

- **Where:** `tools/ops/src/database.ts` `connectionOptions` (`noticeLine` → `redact` → `write`) and `tools/ops/src/migrate-cli.ts:30-34`.
- **Problem:**
  - Both drop `NOTICE`, `DEBUG` and `LOG`, but print the `message` of a `WARNING`, `INFO` or other notice.
  - The `ops` one goes to the `ops` workflow's log on `dev`, passed only through the secrets redactor. A message can quote values.
  - These are deliberate, operator-run on `dev`, and print the message only, not `detail` or `where`. They are the only other production-use postgres.js clients in `services/`, `packages/` or `tools/ops/`.
- **Fix:** no change needed for this PR. If T52 is meant to cover `ops` output too, printing only `severity` and `code` would close it.

---

## What I checked and found sound

### 1. The fix

`services/api/src/connection.ts:36-41` sets `onnotice: () => undefined` before `...transportOptions(url)`. `transportOptions` returns `{}` or `{ ssl }` and nothing else (`packages/domain/src/db/ssl.ts:119`), so nothing overrides it.

postgres.js 3.4.9, as read:

| Where | What it does | Effect here |
|---|---|---|
| `src/connection.js:915-919` `NoticeResponse` | `onnotice ? onnotice(parseError(x)) : console.log(parseError(x))` | `parseError` returns every field: `message`, `detail`, `hint`, `where`, `internal_query`, table and column names. Now dropped. |
| `src/index.js:491` | Passes `o.onnotice` through as given | No URL query key or `PG*` environment variable can set or unset it. Only `defaults` keys are read from those. |
| Every `Connection` | Gets the same options object | `begin`, the API's wrapped `begin`, `reserve` and plain queries all share it. |
| `listen` (`index.js:146`) and `Subscribe` (`subscribe.js:12`) | Build their clients from `{ ...options }` | The options are already parsed and carry `shared`, so `parseOptions` returns them unchanged and `onnotice` is kept. |

- **Probe** (`probe/listen.mjs` in the scratchpad): the listen client's `options.onnotice === onnotice` gave `true`. Notices raised through the listen client and through a reserved connection both went to the handler.
- **Other `console` calls in postgres.js** print nothing from a row:
  - `Unknown Message` and `Unknown Auth` print one byte or code;
  - the `timeout` deprecation is a fixed string;
  - `subscribe.js:107` runs only for logical replication, which the API never uses.
- **Other `postgres(` calls in `services/`, `packages/` and `tools/ops/`:** apart from tests, there are only:
  - the API's `connect` (used once, `services/api/src/start.ts:96`);
  - the worker's `connect` (already `() => undefined`);
  - `tools/ops/src/database.ts` and `tools/ops/src/migrate-cli.ts` (N7).

  `services/api/src` has no `reserve`, `listen` or `subscribe`.

**Dropping, compared with routing through pino.** Dropping is the right call:

- `redactLine` and `redact` (`services/api/src/logging.ts:215-256`) blank `message` and `internal_query`. They do not blank `detail`, `hint`, `where`, `schema_name`, `table_name`, `column_name` or `constraint_name`: none is in `REDACTED_FIELDS` or `REDACTED_WORDS`.
- So `log.warn({ notice })` would print a `detail` such as "Key (…)=(…) already exists" whole.
- If the signal of a warning is wanted later, log only `{ severity, code }` under a fixed message.

**No SQL the API runs raises a notice today.** There is no `RAISE NOTICE`, `WARNING` or `INFO` in `db/`, `services/` or `packages/`. There is no `IF [NOT] EXISTS`, `DROP`, `CREATE` or `TRUNCATE` in `services/api/src`. `tadayo_app`'s `rolconfig` holds only the time limits, and `client_min_messages` is `notice`.

### 2. The tests

**Unit tests at the head:**

```
cd services/api && npx vitest run --fsModuleCache=false src/connection.test.ts      # 9 passed
cd services/worker && npx vitest run --fsModuleCache=false src/connection.test.ts   # 4 passed
```

**Database test at the head:**

```
cd tests && DATABASE_URL=… DATABASE_ADMIN_URL=… npx vitest run --config vitest.db.config.ts --fsModuleCache=false src/db/connection.test.ts   # 4 passed
```

Run five more times: 4 passed each time. Run alone with `-t "no notice"`: 2 passed, 2 skipped. The API's and the worker's notice tests alone with `-t notice`: each passed.

**On `main`'s `services/api/src/connection.ts` with this commit's tests:**

- API unit test: 1 failed, 8 passed ("expected undefined to be type of 'function'").
- Database test: 1 failed, 3 passed ("through the API's": "log … called 1 times").
- This matches `tests-first.log`.

**The spies:**

- **Order:** they go in before `connect`. With the spy moved after `connect` and `onnotice: console.log` planted, the API's unit test passes 9 of 9. That confirms the journal's claim about B2 and shows why the order matters.
- **Restore:** `mockRestore` runs in `finally`, before `sql.end()`.
- **vitest's console handling:** vitest sends a worker's console output over RPC, not through `process.stdout`, so mocking the stdout and stderr writes swallows none of vitest's own reporting.
- **Flakiness:** no flakes seen. I found no stray write inside the window, even with the test run alone.
- **Exceptions:** N4 and N5.

**The planted mistakes** (script `plant.sh`, log `plant.log`). Each was planted alone, the files were restored with `git checkout` after each, and each was run against all three test files.

| Plant | What it does | Result |
|---|---|---|
| M3 | `console.info` | Caught by the database test |
| M4 | `console.warn.bind(console)` | Caught by the database test |
| M5 | `process.stdout.write` | Caught by the database test |
| M10 | `process.emitWarning` | Caught by the database test |
| M1, M2 | A severity filter, in the API and in the worker | **Passed** (S1) |
| M6 | An alias of `console.log` taken at module load | Passed (known; plan section 5) |
| M7 | `LOG_LEVEL === "debug" ? console.log : drop` | Passed (deliberate, environment-gated) |
| M8 | `fs.writeSync(1)` | Passed (N6; plan section 5) |
| M9 | A `setTimeout` print | Passed (N5) |

None of the unit-only checks catch a method other than `console.log`. The database test is the one that holds those.

**Other checks:**

- **Formatting and lint:** `npx prettier --check` on the five changed source and plan files: clean. `npx eslint` on the four test and source files: clean.
- **`services/api` typecheck:** `npx tsc --noEmit` gave 0 errors.
- **`tests` typecheck:** 4 errors in `src/db/ops-spike-time.test.ts`. They come only from my mixed `node_modules` linking: `tools/ops` resolves `@tadayo/domain` into the main checkout. They are unrelated to this PR. The PR's own `typecheck.log` passed.

### 3. The records

- **The journal entry** (section 3.2, stamped 2026-12-04 15:47 UTC) checks out against the evidence logs on these points:
  - the tests-first counts;
  - five runs;
  - B1 to B8, each caught by the tests it names;
  - `b7-before.log`;
  - the `unit` counts: 2+3+38+26+26+15 = 110 files, 47+254+569+513+451+204 = 2,038 tests;
  - `db-tests`: 57 files, 1,065 tests;
  - `guards` passed.

  The exceptions are N1 and N2. In "Not verified", "none is raised today" for Supabase's pooler cannot be verified, but it changes nothing, since the drop is client-side.
- **Block 1.2:** the paragraph "In progress: the API prints no Postgres notice" and step 11 (z) (16) are true at the commit ("On `main`'s `connect` the API's two fail" is right). The exception is N3's numbering in the plan.
- **The T52 audit row:** the added text matches the code and the test names.
- **The table 4.1 row:** "to open" and "Not yet reviewed" were right before the PR was opened.
- **`docs/PROGRESS.md`:** consistent with the above.
- **R5, the copied PR #185 lines** (section 0's Push row, Branches, `ci` on `main`, block 1.2's "In progress" for #185, steps (x) and (z) (15), "Blocked"):
  - They were true at 15:47 UTC. PR #185 was squash-merged as `22d62a1` at 15:51:52 UTC, so they are stale now: "In progress", "Waiting for the founder's word…", "`main` at `48bc832`".
  - The section 0 Push row is word for word `main`'s after #185.
  - The newer head `3df8b1fc` (the merge of `main`) rewrites them as merged: its Branches line reads "`main` at `22d62a1`…" and its paragraph reads "Merged: the reveal push turned on…". That was glanced at only.
- **The PR body:** its claims match the evidence.

### Housekeeping

- `/home/user/Tadayo` was not touched. Its `node_modules` was only linked to.
- No commit, push or GitHub comment was made.
- The review worktree is removed at the end.
