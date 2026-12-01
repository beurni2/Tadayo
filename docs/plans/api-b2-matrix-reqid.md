# The log check reads a request's id as the random value it is (`api/b2-matrix-reqid`)

The api lane's plan for one fix to the privacy matrix's log check, made from `main` at `f00705b` (the ios lane's PR #172). Tests and records only: `tests/src/privacy/scanner.ts`, `tests/src/privacy/scanner.test.ts`, this plan, `docs/JOURNAL.md` and `docs/PROGRESS.md`. No service, contract, migration or workflow file changes, so nothing on `dev` changes.

## 0. What failed

`ci` on `main` at `f00705b` (run 46581979738, its first attempt) failed the `postgres` job's `privacy` step: 10 tests, all from one log line. The log check found "text people wrote at $.reqId (T52)", first in the cell "its star's account deletion asked before the reveal (FQ63, T27), collecting" (`tests/src/privacy/matrix.test.ts` "answers the former member as its account and its row say, and leaks nothing the scanner can find"), and again when it read every line at the end, as line 412716 ("the API's log, at production's level"). The other eight failures, "expected 12 to be 13", follow from that role's test stopping early. PR #172 changed only the app and its documents, and the same tree had passed at `3cfefb4`. The ios lane worked out the cause first and re-ran the job.

## 1. Why it failed

- **What the id is.** `services/api/src/logging.ts` `requestId` is 12 random bytes in base64url: 16 characters of `[A-Za-z0-9_-]`. Fastify takes it as `genReqId`, with `requestIdHeader: false`, so the caller's header is never used. `services/api/src/logging.test.ts` "has an id that is random, not a counter, and never the caller's own header" pins this form.
- **What the check did with it.** `tests/src/privacy/scanner.ts` `logProblems` asks `Needles.holds(value, false)` of every string in a line, the id included. That looks for text people wrote of `SHORTEST_TEXT` (6) characters or more anywhere inside the value, in any case.
- **The odds.** A text of 6 letters matches at one place in an id about once in 32^6 (each letter can come in either case), so about once in 98 million ids over the id's 11 places. A matrix run writes about a million request lines (1,055,557 in the run of section 6), so each such text matches some id about once in 90 runs. A text with digits, `-` or `_` is rarer (1 in 64 for each of those characters), and a text with a space or any other character can't match at all.
- **The text.** The run of section 6 found only two of the texts the log check gathers that could fit inside an id whole. One is `sunday`, from the schedule table's refused body "a weekday that is nobody's day" (`tests/src/privacy/schedule.ts`, `weekdays: ["sunday"]`). It isn't one of the contract's values, since Tadayo's weekdays end on Saturday (`packages/contracts/src/common.ts`), so `textsOf` keeps it as text a request carried. The other is `1794121199999`, a time sent in milliseconds, whose 13 digits never match by chance. So the failure was almost certainly `sunday`, in some mix of cases, inside one of the run's random ids.
- **What the scanner already meant.** `SHORTEST_RUN`'s comment already says a run of 12 characters is long enough that "a random value of the log's own (a request's id) can't hold one by chance". Searching inside the id for whole texts of 6 to 11 characters broke that, and broke it for the id alone. Every other value in a line is the API's own words (`msg`, `op`, `err`'s class and code, `trouble`), which chance doesn't fill.

## 2. The change

- **`REQUEST_ID`.** `tests/src/privacy/scanner.ts` gets `/^[A-Za-z0-9_-]{16}$/`, the scanner's own copy of the form. A line whose `reqId` has any other form fails with "a request id the API doesn't make at $.reqId". That covers an id taken from a header, a counter or content, and a non-string value, whatever it holds, and such an id is still searched in full. This check is new: before, the id's form wasn't checked at all. Every request line in the matrix has an id, so if `requestId`'s form ever changes, every line fails.
- **`Needles.holdsInRandom`.** It makes the same lookups as `holds`, but a needle shorter than `SHORTEST_RUN` (12) is looked for only whole, never inside the value. In a 16-character id it still finds:
  - a text of 12 to 16 characters inside the id;
  - with cuts, a run of 12 characters of a longer text;
  - the id inside a text;
  - the id itself.
- **`logProblems`.** It uses `holdsInRandom` for `$.reqId` once the id has the right form. Every other value is checked as before, and so are the kept-back values and tokens. Those are 16-digit post ids, UUIDs, object keys, the test address and long tokens: none is short enough to land inside an id by chance, and they never caused this failure.
- **The odds left.** A text of 12 to 16 of the id's characters lands inside an id at most about 5 in 32^12 (roughly 4 in 10^18) times per id per text. The run of section 6 gathered 13,245 texts. Their runs of 12 characters number well under a million, and a million ids give at most about one chance match in half a million runs.

## 3. What the check gives up, and why that is safe (T58)

T58 says checks only get stronger. This change narrows one search, and the PR says so. Inside a well-formed id, a text of 6 to 11 base64url characters is no longer looked for. The API builds the id only from random bytes (`requestId`, `genReqId`, `requestIdHeader: false`, pinned by `logging.test.ts`), so such a text can only be there by chance, not as a leak. Everything that could carry a leak is still checked:
- an id of any other form;
- an id that is, or is part of, something someone wrote;
- a text of 12 characters or more, or a run of 12, inside the id;
- every other value of the line, exactly as before.

The new form check is a strengthening.

The alternative is to leave the check as it is and accept a red `main` about once in a few hundred matrix runs per short text, re-running each time. That trains everyone to re-run a red privacy check, which is worse.

## 4. Tests, written first

`tests/src/privacy/scanner.test.ts` "reads the request's id as the random value the API makes: a text shorter than 12 characters inside it is chance, a longer one or a run of 12 of one isn't, and an id of any other form is refused (main's ci run 46581979738)". It failed on `main`'s scanner at its first check: an id holding `brUnch` was refused. It checks:
- an id holding a 6-letter text (`brUnch`, `BRUNCH`) passes;
- the same text under `trouble` fails;
- a 12-letter text (`Pancakeparty`) inside an id fails, and so do runs of 12 of a 15-letter text (`Sunsetatthepier`) at the start, the end, in capitals and cut at both ends;
- an id that is a text, or is part of one, fails;
- ids of 15 or 17 characters, with a `.`, empty, a number, `null` and an object each fail on their form alone;
- `Brunch at 10 am!` and `Brunch` fail on their form and on the text;
- a line with no id passes.

## 5. Planted mistakes

`breakages.py` (in the session's scratch folder, `rq/`; each mistake run against `scanner.test.ts`, then the file restored and its hash checked) has 10 entries. 8 were caught by the new test, and `random-for-every-value` by "catches a caption…" too:
1. the random search as before (`SHORTEST_TEXT`);
2. the runs of 12 left out;
3. 12 itself left out (`>`);
4. the form check removed;
5. the form loosened to 16 or more;
6. the random search for any string id;
7. the random search for every value;
8. the random search for every key ending in `Id` and for `trouble`.

2 survive as equivalent:
- the whole-value lookup left out of the random search;
- the part-of-a-text lookup left out of the random search.

In a 16-character id, a text equal to the id is 16 characters long, so the search for texts of 12 or more inside the id finds it. And a text the id is part of is longer than 12, so its runs of 12 are indexed and found. The test keeps both expectations so the behaviour is pinned anyway.

## 6. The run behind the numbers

A scratch copy of `main` with a probe in `matrix.test.ts`, never committed, ran the whole `privacy` step locally on PostgreSQL 16 made like `ci`'s: 18 files, 555 tests, all passing, in 21 minutes. The probe listed every text the log check gathered that could fit inside an id whole (6 to 16 characters, all base64url), and counted the run's request ids. It found:
- 13,245 texts;
- 1,055,557 ids, each 16 characters, 1,055,551 of them distinct (the 6 repeats are lines of the same request);
- 2 texts that fit: `sunday` and `1794121199999` (section 1).
