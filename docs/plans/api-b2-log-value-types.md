# The log check gives each value the kind the API writes (api lane, B2)

Branch `api/b2-log-value-types`, from `main` at `563a315` (PR #174). Two follow-ups from PR #174's second review (`docs/plans/api-b2-log-repeated-key.md` section 8; the journal's block 1.2, step 11 (z) (14)). Tests and records only: `tests/src/privacy/scanner.ts`, `tests/src/privacy/scanner.test.ts` and documents. No code the API runs, no contract, migration or workflow file, so nothing on `dev` changes.

## 0. What is wrong

The privacy matrix's log check (`tests/src/privacy/scanner.ts` `logProblems`, T52 and T16; the outside audit's A14) reads every string of a line, values and keys, for text people wrote, kept-back values, tokens and links. It reads no number for what it holds, and it doesn't ask what kind of value each key holds. So a photo's location written as numbers passes, at the top level (`"ms":37.7749`) or below it (`{"trouble":{"lat":37.7749,"lng":-122.4194}}`), and so does any object or array under a key the API writes as a plain value. Only a number under `reqId` is refused, for its form (`REQUEST_ID`).

And `services/api/src/failure-count.ts` writes `log.warn({ err: error, kept }, "failure not counted")` when a write of the failure counts fails (PR #153; `docs/plans/api-b2-failure-alerts.md` section 1.2: the line says "how many failures it kept"). `kept` isn't in `LOG_KEYS`, so the check would refuse a line the API really writes if a run of the matrix ever failed to count a failure. It fails closed (a red matrix, not a leak), and no run has written that line.

## 1. The change

- `LOG_KINDS`: for each key of `LOG_KEYS` but `reqId`, the one kind of value the API writes under it, from `services/api/src/logging.ts` and the lines it writes:
  - `level`: one of pino's levels (10, 20, 30, 40, 50 or 60);
  - `time` (pino's), `ms` (`Math.round(reply.elapsedTime)`) and `kept`: a whole number of 0 or more;
  - `status`: an HTTP status, a whole number from 100 to 599;
  - `msg`, `op` (the contract's operation id), `preflight` (the operation a preflight is for) and `trouble` (`Trouble` in `services/api/src/identity/token.ts`): a string;
  - `err`: an object with a string `type` and, when it has one, a string `code`, and no other key (`safeError`).

  `reqId` has none: its form is checked already (`REQUEST_ID`), which a value that isn't a string fails.
- `logProblems`: a top-level value that isn't its key's kind fails with "a value at $.<key> that isn't <the kind>", alongside every other problem the line has. The values and keys inside it are read as before.
- `LOG_KEYS` gains `kept` (the decision in section 2), typed as a whole number.

This adds refusals. The one thing it allows that `main`'s check refuses is the key `kept` holding a whole number (section 2).

## 2. Why

**Kinds, not a reading of numbers.** A number can't be looked for in text people wrote, since nobody's caption is a number, but a number can still carry what a person gave the app: where a photo was taken, a phone number, a birthday. The API writes a number only as pino's level and time, a status, a duration and a count, and every other value as a string or `err`'s fixed shape, so holding each key to its kind refuses any other number, object or array without the check having to guess what a number means. It is the shape rule PR #174's first review preferred for nested objects, applied now to every key; reading keys below the top level (PR #174, F2) stays, so a key inside `err`, or inside a value refused for its kind, is still read.

**What still passes.** A whole number under `time`, `ms`, `status`, `kept` or `level` that is in its range, whatever it means: `"ms":377749` passes. Ranges tighter than the kinds (a duration under the API's time limits) would tie the check to settings it doesn't own, and the values the API writes there come from its own clock and counters, never from a request. Recorded here, not built.

**`kept` allowed, as a whole number.** The line is the API's own, from an approved plan (PR #153), and says only how many failures waited for the next write: a count, of the kind `ms` already is. Changing the line instead would drop that count from the only record of an outage the founder's alert can't see (the counts themselves are what failed to be written). Allowing it widens the check by one key, so it is named on the founder's card (T58): the check still refuses every other key, and `kept` holding anything but a whole number.

## 3. Tests

`tests/src/privacy/scanner.test.ts`, in "the API's log as the scanner reads it":
- "passes the request line and the warnings the API writes" gains the preflight's request line (`preflight` and no `op`) and the line `failure-count.ts` writes, `{"level":40,…,"err":{"type":"Error","code":"57P01"},"kept":1,"msg":"failure not counted"}`, as `services/api/src/app.test.ts` "still answers the 500 when its count fails, and logs that by the error's class and code alone" pins it, and an `err` with no code.
- New: "refuses a value of a kind the API doesn't write under its key, so a number, object or array can't pass unread (PR #174's second review)": a photo's location as a number at `ms` and as an object at `trouble` (the review's two lines), and for each key values of other kinds, 23 lines in all, each naming exactly the keys whose kind it breaks: a level that isn't pino's (35) and a level as its name, a time as a string, a status as a string, past 599 and below 100, a duration below 0 and as a string, a count with a fraction and below 0, a message as a number, an operation as an array, a preflight as `true`, a trouble as a number, and an error as a string, with no `type`, with a number for its `type` or its `code`, with a key besides `type` and `code`, as an array and as `null`. The words of five problems are pinned whole (the two locations, a status of 600, a level of 35 and an error with another key).
- New: "names a kind for every key the log may write but reqId, whose form is checked instead" (`LOG_KINDS` against `LOG_KEYS`), so a key added later can't go untyped.
- Each existing case whose line holds an object or array under a key other than `err`, or an `err` of another shape, gains exactly the new problem in its exact list, and no problem is removed from any case: one line of the request id's test (PR #173: an `err` holding a `reqId`), five refused and five once-written lines of the repeated-key test, and seven lines of the keys test (PR #174). The repeated-key test's list of lines that write no key twice, which expected no problem, now gives each line its expected list (`once`), since five of them hold such a value.

On `main`'s check (`563a315`), the new tests fail, and so do the three tests whose cases gained the new problem: 6 of 119 (`tests-first.log`). The `failure-count.ts` line fails with "a key the API's log doesn't write: kept", the line holding a location at `ms` gives no problem at all, and with each refused case's check made soft in a scratch copy, none of the 23 lines gives a refusal for its kind (`tests-first-soft.log`).

## 4. Planted mistakes

`breakages.py` (on `evidence`, section 5) plants one mistake at a time in the kinds or their call, runs `scanner.test.ts`, and restores the file, checking its hash: the call removed; each of the 10 kinds made to accept anything, one at a time; a whole number not required (any number of 0 or more for `ms`); a negative count accepted; the status's range dropped; pino's levels not checked (any number); `err`'s extra keys accepted; `err`'s `code` not checked; `err` without `type` accepted; `kept` left out of `LOG_KEYS`; and the problem naming the value instead of its key. All 20 caught, each by at least one failing test.

And one mistake in the API's own logging, through the whole `privacy` suite (`api-mistake.sh`, in the same scratch worktree, `services/api/src/logging.ts` restored and its hash checked): `requestLine` writes the request's duration unrounded (`ms: reply.elapsedTime`), a number with a fraction on every request line. 28 of the suite's 560 tests failed, all in `matrix.test.ts`, and every problem printed was "a value at $.ms that isn't a whole number of 0 or more".

## 5. Runs and evidence

On `evidence` under `api/b2-log-value-types/<the first commit's short sha>/`, with the scripts, each log's header holding the commit and the hashes of the files it ran:
- `tests-first.log`: `main`'s scanner with the committed test file: the new tests fail. `tests-first-soft.log`: the same, the new test's per-case check made soft in a scratch copy, so every case's outcome shows.
- `breakages.log`: the planted mistakes of section 4, in a detached scratch worktree of `main` holding the committed `scanner.ts` and `scanner.test.ts`.
- `privacy.log`: one whole local `privacy` run (Postgres 16 made like `ci`'s): 18 files, 560 tests passed, so no line the matrix collects holds a value of another kind than its key's.
- `api-mistake.log`: the mistake in the API's own logging of section 4, through the whole `privacy` suite.
- `format.log`, `lint.log`, `typecheck.log`, `copy-lint.log`, `guards.log`: `python3 tools/ci/ci_steps.py <step>`.

## 6. Review

A fresh reviewer at full depth (a privacy check: the founder's rule of 2026-11-11 keeps privacy work at full depth), its findings fixed or answered in the PR; then the founder's card, naming `kept` as the one key the check now allows.
