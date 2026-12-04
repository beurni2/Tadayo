# The API prints no Postgres notice (`api/b2-api-notices`)

Step 11 (z) (15) of the api lane's block (`docs/JOURNAL.md` section 1.2): the narrow check of `16cd43e`, PR #176's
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
  client's `onnotice` a function that isn't `console.log`, and calling it with a notice prints nothing. On `main`'s
  `connect` it fails (no `onnotice`).
- `tests/src/db/connection.test.ts` "prints nothing when Postgres sends a notice quoting a value, through the API's"
  and "…, through the worker's" (the ci step `db-tests`): Postgres itself sends a notice (`RAISE NOTICE` in a `DO`
  block, inside the service's `begin`, so the API's transaction limits run too), with the five console methods and
  stdout's and stderr's writes spied before the client is built; none is called. On `main` the API's fails and the
  worker's passes.
- `services/worker/src/connection.test.ts`: its notice test now spies before the client is built, as the API's does.
  Spied after, an `onnotice` that was `console.log` itself kept the original function and printed past the spy, so
  the test passed.

## 4. Breakages

Each planted alone in `services/api/src/connection.ts` or `services/worker/src/connection.ts`, against the three test
files, the file restored and its hash checked after (`runs.sh` on `evidence`):

- B1: the API's `onnotice` removed. B2: the API's `onnotice` is `console.log`. B3: it calls `console.error`. B4: it is
  overwritten by `undefined` from a spread after it. B5: the worker's `onnotice` removed. B6: the worker's calls
  `console.warn`. B7: the worker's is `console.log`. B8: the API's writes the notice's message to stderr.

Before the spies moved ahead of `connect`, B2 passed every test (the client kept the original `console.log`), and so
would have B7: that is why the tests spy first.

## 5. What the tests don't hold

An `onnotice` that keeps the original `console.log` from before the spies (an alias made when the module loads), or
that prints through another channel (a `node:fs` write to descriptor 1 or 2, a logger of its own) passes. Each takes a
deliberate change to `connect`, which a review reads; the one ordinary form, no `onnotice`, is caught by both tests.
