# The API prints no Postgres notice (`api/b2-api-notices`)

Step 11 (z) (16) of the api lane's block (`docs/JOURNAL.md` section 1.2): the narrow check of `16cd43e`, PR #176's
fifth commit, found on `main` that the API's connection prints each notice Postgres sends
(`docs/plans/api-b2-log-value-types.md` section 11, finding 4). PR #176 changed tests only, so the fix was left for a
branch of its own, made from `main` at `48bc832` once PR #176 had merged.

## 1. What is wrong

`services/api/src/connection.ts` `connect` gives postgres.js 3.4.9 no `onnotice`, and postgres.js then writes each
notice with `console.log(parseError(x))` (`src/connection.js` `NoticeResponse`): the notice whole, its message, detail,
hint and where, past pino, its redaction (`redactLine`, `safeError`) and the privacy matrix's log check. A notice can
quote a row's values (T52: logs carry no content). The worker's connection already drops them
(`services/worker/src/connection.ts`, `onnotice: () => undefined`), with its own test.

No SQL the API runs raises a notice today: no `RAISE NOTICE`, `RAISE WARNING` or `RAISE INFO` in `db/`, `services/` or
`packages/`, and no `IF EXISTS` or `IF NOT EXISTS` in `services/api/src` or `packages/domain/src`. So this closes a way
in rather than a leak seen: a later migration's function, an extension's notice or Postgres's own (a `DROP … IF
EXISTS` that finds nothing) would reach the API's output whole.

## 2. The change

- `services/api/src/connection.ts` `connect`: `onnotice: () => undefined`, as the worker's, given before
  `transportOptions(url)`, which adds `ssl` alone. The file's opening comment says why.
- No other code, route, table or migration. The contract and the app are untouched.

## 3. Tests, first

- `services/api/src/connection.test.ts` "prints no notice Postgres sends: a notice can quote a row's values (T52)":
  `console.log` spied before the client is built (so an `onnotice` that is `console.log` itself is the spy too), the
  client's `onnotice` a function that isn't `console.log`, and calling it with a notice of each severity Postgres
  sends as one (`NOTICE`, `WARNING`, `INFO`, `LOG`, `DEBUG`) prints nothing. On `main`'s `connect` it fails (no
  `onnotice`).
- `tests/src/db/connection.test.ts` "prints nothing when Postgres sends a notice quoting a value, through the API's"
  and "…, through the worker's" (the ci step `db-tests`): Postgres itself sends a notice, a warning and an info
  (`RAISE` in a `DO` block, inside the service's `begin`, so the API's transaction limits run too), with seven
  console methods (`log`, `info`, `warn`, `error`, `debug`, `dir` and `dirxml`: in vitest's worker `dir` and `dirxml`
  go through none of the other five, nor through `process.stdout`) and `process.stdout`'s and `process.stderr`'s
  writes spied before the client is built and kept until the client has ended and a timer has fired; none is called. On `main` the API's fails and the worker's
  passes. Beside them, a control, "Postgres sends the notice, the warning and the info the tests raise to a client
  that records them (the control)": the same statement on a plain client whose `onnotice` records each severity, which
  must see all three, so the statement is shown to raise what a client receives. Postgres sends an info whatever the session's `client_min_messages` says, so a session that
  asks for fewer notices still gets one and can't make the two tests pass with nothing sent.
- `services/worker/src/connection.test.ts`: its notice test now spies before the client is built, as the API's does,
  and hands it every severity. Spied after, an `onnotice` that was `console.log` itself kept the original function
  and printed past the spy, so the test passed.
- In each, the client is built inside the `try`, so a `connect` that throws leaves no spy in place.

## 4. Breakages

Each planted alone in `services/api/src/connection.ts` or `services/worker/src/connection.ts`, against the three test
files, the file restored and its hash checked after (`runs.sh` on `evidence`):

- B1: the API's `onnotice` removed. B2: the API's `onnotice` is `console.log`. B3: it calls `console.error`. B4: it is
  overwritten by `undefined` from a spread after it. B5: the worker's `onnotice` removed. B6: the worker's calls
  `console.warn`. B7: the worker's is `console.log`. B8: the API's writes the notice's message to stderr.
- Since the review: B9 and B10, the API's and the worker's `onnotice` printing every notice but a `NOTICE` (close to
  the `ops` scripts' filter, `tools/ops/src/output.ts` `noticeLine`, which drops a `DEBUG` and a `LOG` too); B11, the
  API's `onnotice` removed and the session asking only for warnings (`client_min_messages`); B12, the API's printing
  a moment later (`setTimeout`); B13, the API's a bound `console.warn`.
- Since the narrow check: B14 and B15, the API's and the worker's `onnotice` calling `console.dir`; B16, the API's
  calling `console.dirxml`; B17, the API's a bound `console.dir`; B18, the API's the `ops` scripts' exact filter
  (`noticeLine`'s); B19, the API's calling `console.count` with the message; B20, the API's calling `console.time` and
  `console.timeLog` with it.

Before the spies moved ahead of `connect`, B2 passed every test (the client kept the original `console.log`), and so
did B7 against `main`'s worker test: that is why the tests spy first. Against the first commit's tests
(`breakages-before.log`), B9 and B10 passed every test, since the tests raised and handed over a `NOTICE` alone; the
database test missed B11, with no info raised and no control (the unit test caught it, by the missing `onnotice`); and
a print put off by a timer, caught there as B12, passed in the review's own run, since the test asserted before it
could run. B13 was caught there too. Against the second commit's database test (`breakages-before.log` beside its
runs), B14 to B17 passed every test: in vitest's worker `console.dir` and `console.dirxml` print through neither the
five methods it spied nor `process.stdout`, so it spies them too now.

## 5. What the tests don't hold

An `onnotice` that keeps the original `console.log` from before the spies (an alias made when the module loads), that
prints through another channel (a `node:fs` write to descriptor 1 or 2, as pino's own destination writes, or a logger
of its own), that prints later than a timer's turn after the client ends, or that prints only under a setting the
tests don't set (an environment variable such as a debug log level) passes. Each takes a change to `connect` that
prints a notice on purpose, which a review reads; the ordinary forms, no `onnotice` and a filter that keeps warnings,
are caught by both tests.

## 6. Outside this PR

The review of the first commit noted that `tools/ops/src/database.ts` (through `output.ts` `noticeLine`) and
`tools/ops/src/migrate-cli.ts` print the message of a notice that isn't routine (a `WARNING`, an `INFO`), on purpose,
so an operator sees a migration's warnings; the `ops` workflow's log on `dev` holds it, with the secrets held back.
Nothing in `db/` raises a warning or an info today. Whether T52 reaches the `ops` scripts' output (printing a
warning's severity and code alone would close it) is left for a slice of its own, and recorded in the journal.
