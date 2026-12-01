# The log check reads a request's id as the random value it is (`api/b2-log-request-id`)

The api lane's plan for one fix to the privacy matrix's log check, made from `main` at `f00705b` (the ios lane's PR #172). Tests and records only:
- `tests/src/privacy/scanner.ts`, `tests/src/privacy/scanner.test.ts` and `tests/src/privacy/matrix.test.ts`;
- `services/api/src/logging.test.ts`, a test of the API's logger: no code the API runs changes;
- this plan, `docs/JOURNAL.md` and `docs/PROGRESS.md`.

No service code, contract, migration or workflow file changes, so nothing on `dev` changes.

This branch re-applies `api/b2-matrix-reqid` (its one commit, `e5ea2fe`) with the findings of that commit's two reviews fixed (section 7). That commit's journal heading named no PR in the template's form (`PR to open`), so `ci`'s `guards` and `tools` jobs failed on it. The log is append-only, so no later commit on that branch could correct the heading. That branch is left as it is, and no PR is opened from it (CLAUDE.md, "Git").

## 0. What failed

`ci` on `main` at `f00705b` (run 46581979738, its first attempt) failed the `postgres` job's `privacy` step: 10 tests, all from one log line.
- The log check found "text people wrote at $.reqId (T52)". It found it first in the cell "its star's account deletion asked before the reveal (FQ63, T27), collecting" (`tests/src/privacy/matrix.test.ts` "answers the former member as its account and its row say, and leaks nothing the scanner can find").
- It found it again when it read every line at the end, as line 412716 ("the API's log, at production's level").
- The other eight failures, "expected 12 to be 13", follow from that role's test stopping early.

PR #172 changed only the app and its documents, and the same tree had passed at `3cfefb4`. The ios lane worked out the cause first and re-ran the job. Its second attempt passed, and so did `deploy-dev`'s re-run (46581979745).

## 1. Why it failed

- **What the id is.** `services/api/src/logging.ts` `requestId` is 12 random bytes in base64url: 16 characters of `[A-Za-z0-9_-]`. Fastify takes it as `genReqId`, with `requestIdHeader: false`, so the caller's header is never used. `services/api/src/logging.test.ts` "has an id that is random, not a counter, and never the caller's own header" pins this.
- **What the check did with it.** `tests/src/privacy/scanner.ts` `logProblems` asked `Needles.holds(value, false)` of every string in a line, the id included. That looks for text people wrote of `SHORTEST_TEXT` (6) characters or more anywhere inside the value, in any case.
- **The odds.** A text of 6 letters matches one place in an id about once in 32^6, since each letter can come in either case. That is about once in 98 million ids over the id's 11 places. A matrix run writes about a million lines with an id (1,055,557 in the run of section 6), so each such text matches some id about once in 90 runs. A text with digits, `-` or `_` is rarer (1 in 64 for each of those characters), and a text with a space or any other character can't match at all.
- **The text.** The run of section 6 found only two of the texts the log check gathers that could fit inside an id whole.
    - One is `sunday`, from the schedule table's refused body "a weekday that is nobody's day" (`tests/src/privacy/schedule.ts`, `weekdays: ["sunday"]`). It isn't one of the contract's values, since Tadayo's weekdays end on Saturday (`packages/contracts/src/common.ts`), so `textsOf` keeps it as text a request carried.
    - The other is `1794121199999`, a time sent in milliseconds, whose 13 digits never match by chance.

    So the failure was almost certainly `sunday`, in some mix of cases, inside one of the run's random ids. The CI log names only the path, `$.reqId`, not the text.
- **What the scanner already meant.** `SHORTEST_RUN`'s comment already says a run of 12 characters is long enough that "a random value of the log's own (a request's id) can't hold one by chance". Searching inside the id for whole texts of 6 to 11 characters broke that, and broke it for the id alone. Every other value in a line is the API's own words (`msg`, `op`, `err`'s class and code, `trouble`), which chance doesn't fill.

## 2. The change

- **`REQUEST_ID`.** `tests/src/privacy/scanner.ts` gets `/^[A-Za-z0-9_-]{16}$/`, the scanner's own copy of the form. A line whose `reqId` has any other form fails with "a request id the API doesn't make at $.reqId". That covers an id of another form taken from a header, a counter or content, and a value that isn't a string (a number, `null`, an object, an array). Such an id is still searched in full. Every request line in the matrix has an id, so if `requestId`'s form ever changes, every line fails. This check is new: before, the id's form wasn't checked at all.
- **The ids the generator made (the privacy review's P1).**
    - `LogFacts` gets `made`: every request id the app's own generator made while the lines were written.
    - In `matrix.test.ts`'s `beforeAll`, between `buildApp` and `app.ready()`, the matrix wraps the instance's own generator (`app.genReqId`) with `app.setGenReqId`. Production's generator, `requestId`, still makes every id, and the wrapper records each one in `madeIds` as it is made. Fastify takes a new generator only before the instance is ready, and its plugins' instances inherit the root's (`fastify` 5.12.7: `setGenReqId` and `lib/req-id-gen-factory.js`; `lib/plugin-override.js` makes each with `Object.create`).
    - A line whose `reqId` has the form but isn't one the generator made fails with "a request id the app's generator didn't make at $.reqId", and is searched in full. That is an id a binding or a line's own fields wrote (`request.log.child({ reqId })`, `log.info({ reqId })`), the one path the form check alone left open.
    - The matrix's last test checks that the wrapper made exactly one id for each request the app was sent (`madeIds.size` is `sentTo(app)`). So no request's id came from anywhere else, and none was made twice.
- **`Needles.holdsInRandom`.** It makes the same lookups as `holds`, but a needle shorter than `SHORTEST_RUN` (12) is looked for only whole, never inside the value. In a 16-character id it still finds:
    - a text of 12 to 16 characters inside the id;
    - with cuts, a run of 12 characters of a longer text;
    - with cuts, the id inside a text;
    - the id itself.
- **`logProblems`.** It uses `holdsInRandom` for `$.reqId` only when the id has the form and the generator made it. The rest is checked as before:
    - every other value, an id nested anywhere else (`$.err.reqId`) included;
    - the kept-back values and the tokens, everywhere, inside the id too.
- **`services/api/src/logging.test.ts` (the privacy review's P2; the second review's R2).** The test of the id now also sends a header of the id's own form holding a short text (`q2ZbrUnchXk1vR3m`, as `x-request-id` and `request-id`). It checks that no logged id is that header and that the log never holds `brUnch`. Before, the test sent only `evil`, so a generator that used a caller's header of the right form would have passed it. It also checks that the built app's generator is `requestId` itself (`app.genReqId`; Fastify wraps the generator only to read a header first, so this holds for a header of any name), and that the first characters of 200 ids take more than 20 values, about 61 of 64 for random bytes and one for a counter of any width.
- **The odds left.** A text of 12 characters or more, or a run of 12 of one, lands inside a 16-character id by chance at most about 5 in 32^12 times (roughly 4 in 10^18) per run of 12 per id.
    - The run of section 6 found 13,235 texts that hold a run of 12 base64url characters, most of them a world's 12-character mark, which its texts share. It didn't count their distinct runs.
    - With as many as a million distinct runs and a million ids, a run of the matrix meets fewer than one chance match in about 200,000 runs.
    - This leftover risk isn't new: the search for runs of 12 already applied to the id on `main`.

## 3. What the check gives up, and why that is safe (T58)

T58 says checks only get stronger. This change narrows one search, and the PR says so.

**What is no longer looked for.** A text of 6 to 11 base64url characters inside a request id that has the form and that the app's own generator made.

**Why that is safe.** The generator builds that id only from random bytes (`requestId`, `genReqId`, `requestIdHeader: false`). `logging.test.ts` pins this on the built app: its generator is `requestId` itself, which Fastify would wrap if it read a header of any name first; its ids are random, not a counter (the first characters of 200 ids take dozens of values); and a caller's header, of any form, is never the id. And the matrix checks that each such id came from that generator. So a text inside it can only be there by chance, never as a leak.

Everything that could carry a leak is still checked:
- an id of any other form, and an id of the form that the generator didn't make;
- an id that is, or is part of, something someone wrote;
- a text of 12 characters or more, or a run of 12, inside the id;
- a kept-back value or a token inside the id;
- every other value of the line, exactly as before.

The two new checks, the id's form and its maker, are strengthenings.

**Why 12 (the general review's G6).** 12 is `SHORTEST_RUN`, the length whose comment already promises that a random id can't hold one by chance. A lower threshold would keep texts of 10 or 11 characters in the search. For a letters-only text of length L, the odds of it landing inside one id are about (17 − L) / 32^L. Over a run's million ids, that comes to:

| L | Chance matches per run, for each such text |
|---|---|
| 9 | about 2.4 in 10^7 |
| 10 | about 6.6 in 10^9 |
| 11 | about 1.8 in 10^10 |

Each is small. But the generator made the id from random bytes, so any text found there is chance, never a leak. Keeping 10 and 11 in the search would add only those chance failures and catch nothing. 12 also keeps one rule for what a random value can hold, instead of a second constant.

**The other choices.**
- **Leave the check as it is.** `main` would be red about once in 90 runs for each letters-only text of 6 characters, as `sunday` is, and less often for longer texts or ones with digits. Each time, someone re-runs it. That trains everyone to re-run a red privacy check, which is worse.
- **Narrow without recording the generator's ids**, as `e5ea2fe` did, on the form alone. That leaves open an id of the right form written by a binding or a line's own fields. The privacy review's P1 closed that path, and this branch takes it.

## 4. Tests, written first

`tests/src/privacy/scanner.test.ts` "reads the request's id as the random value the API makes: a text shorter than 12 characters inside one its generator made is chance, a longer one or a run of 12 of one isn't, and any other id is refused (main's ci run 46581979738)". Its first form, in `e5ea2fe`, failed on `main`'s scanner at its first check: an id holding `brUnch` was refused. It checks:
- these pass:
    - an id the generator made holding a 6-letter text (`brUnch`, `BRUNCH`);
    - one holding an 11-letter text (`Elevenchars`), the boundary;
    - one with `-` and `_` (`q2Zt0b9a-k1v_3mW`), the id's whole alphabet;
    - one holding a text shorter than 6 (`Ana`), which is looked for only whole anywhere;
- these fail:
    - the same 6-letter text under `trouble`;
    - the same text under an id nested in `err`;
- inside an id the generator made, these fail:
    - a 12-letter text (`Pancakeparty`);
    - the whole 15-letter text `Sunsetatthepier` with a character after it;
    - runs of 12 of it cut at the end (`xxxxSUNSETATTHEP`, in capitals), cut at the start (`unsetatthepierxx`), and cut at both ends (`xxnsetatthepiexx`);
- an id that is a text, or is part of one, fails;
- a kept-back value or a token inside the id fails. That includes a 16-digit post id, which has the id's form, kept back, and a token equal to the id;
- these each fail on their form alone: ids of 15 or 17 characters, one with a `.`, one of 16 characters with a space, an empty one, a number, `null`, an object, and an array holding a well-formed id;
- `Brunch at 10 am!` and `Brunch` fail on their form and on the text;
- an id of the right form that the generator didn't make fails on its maker, and a text inside it is looked for in full;
- a line with no id passes.

Every other test of the log in that file gives its facts the ids its lines carry.

`services/api/src/logging.test.ts` "has an id that is random, not a counter, and never the caller's own header" gains the header of the id's own form, the built app's generator, and the spread of 200 ids' first characters (section 2).

## 5. Planted mistakes

`breakages.py` has 25 entries. Each mistake is planted in `tests/src/privacy/scanner.ts`, or in `services/api/src/logging.ts` for the last three, and run against that file's own tests. Then the file is restored and its hash checked. 23 were caught. The 20 caught in the scanner were caught by the new scanner test (`random-for-every-value` also by "catches a caption…"), and the generator's three by `logging.test.ts`'s test of the id. Entries 19 to 23 below came from the second review (R2, R4).

1. the random search as before (`SHORTEST_TEXT`);
2. the random search from 11 (`SHORTEST_RUN - 1`);
3. the random search from 8 (`SHORTEST_CUT`);
4. the runs of 12 left out;
5. 12 itself left out (`>`);
6. the form check removed;
7. the form loosened to 16 or more;
8. the form tested on any value (`String(id)`);
9. the generator check removed;
10. its refusal removed;
11. the random search for any string id;
12. the random search for every value;
13. the random search for an id nested anywhere (`endsWith("reqId")`);
14. the random search for every key ending in `Id` and for `trouble`;
15. the kept-back values sent through the random search;
16. the tokens sent through the random search;
17. the tokens skipped for the id;
18. a generator that takes a caller's header of the id's own form;
19. the form without `-` and `_`;
20. the form with a space;
21. the random search looking for texts shorter than 6 inside the id (`shortInside`);
22. a header of another name read first (`requestIdHeader: "x-trace-id"`);
23. a counter of the id's form for `requestId`.

2 survive as equivalent:
- the whole-value lookup left out of the random search;
- the part-of-a-text lookup left out of the random search.

In a 16-character id, a text equal to the id is 16 characters long, so the search for texts of 12 or more inside the id finds it. And a text the id is part of is longer than 12, so its runs of 12 are indexed and found. The test keeps both expectations so the behaviour is pinned anyway.

The wrapper in `matrix.test.ts` has no planted mistake, since each would take a whole matrix run of about 21 minutes. If the wrapper didn't record the ids, every request line of the matrix would fail on its maker, and `madeIds.size` would not be `sentTo(app)`.

The script and its output are on `evidence` (section 6): the first commit's 20 entries, and the second commit's 25. `e5ea2fe`'s 10 entries (8 caught, 2 equivalent) are there too.

## 6. The runs behind the numbers

- **The probe of `main`.** A scratch copy of `main` at `f00705b` ran the whole `privacy` step locally, on PostgreSQL 16 made like `ci`'s: 18 files, 555 tests, all passing, in 21 minutes. It had a probe in `matrix.test.ts` that was never committed. The probe listed every text the log check gathered that could fit inside an id whole (6 to 16 characters, all base64url), and counted the run's request ids. It found:
    - 13,245 texts;
    - 13,235 texts longer than 12 characters that hold a run of 12 base64url characters;
    - 1,055,557 lines with an id, each id 16 characters, 1,055,551 of them distinct (the 6 repeats are lines of the same request);
    - 2 texts that fit: `sunday` and `1794121199999` (section 1).

  This run used `main`'s scanner, not this branch's.
- **`e5ea2fe` on `ci`.** Run 46599094532: the `postgres` job, with the privacy matrix and `e5ea2fe`'s scanner, passed. `guards` and `tools` failed on the journal's heading (the top of this plan).
- **This branch's code.** One whole local `privacy` run of the first commit's code: 18 files and 556 tests passed. `ci` at the first commit, `ce6778a` (run 46605095357), passed every job, the privacy matrix with the generator's wrapper among them. The second commit changes only the two unit tests and the records, so `ci` runs the matrix again on it.

On `evidence`, under `api/b2-log-request-id/ce6778a/` (the first commit) and `api/b2-log-request-id/<the second commit's short hash>/` (its 25 planted mistakes):
- `probe-of-main/`: the probe's patch, its output and its run's log;
- `breakages/`: the planted mistakes and their output;
- `first-commit-breakages/`: `e5ea2fe`'s planted mistakes;
- `privacy/`: this branch's whole `privacy` run.

## 7. The reviews of `e5ea2fe`

Two fresh reviewers read `e5ea2fe` with the diff and the sources: one for privacy and tests, one general. Neither found a way for a real leak to pass. Each finding is fixed here or answered.

**The privacy review, with no finding it held must-fix:**
- **P1 (should-fix): an id of the right form written by a binding or a line's own fields would pass.** Fixed: the generator's ids are recorded and checked (section 2).
- **P2 (should-fix): the logging test sent only a 4-character header.** Fixed (section 2).
- **P3 (nit): `#scan`'s comment was wrong for the new case, and two comments stated chance as certainty.** Fixed: `#scan`, `holdsInRandom` and the test's comment.
- **P4 (should-fix) and G12: "once in a few hundred runs" contradicted section 1's "about once in 90".** Fixed in section 3.
- **P5 and G13: the odds left were per run of 12, not per text, and "one in half a million" didn't follow.** Fixed in section 2: fewer than one in about 200,000 runs with as many as a million runs, unchanged by this branch.
- **P6 and G13: "request lines" for lines with an id.** Fixed in sections 1 and 6.
- **P7 (nit): three mistakes would survive** (an array id, a nested id, the tokens through the random search). Fixed: each has a case (section 4) and a planted mistake (section 5: 8, 13, 16 and 17).
- **P8 (nit): the kept-back values' and tokens' lengths were asserted, not measured.** Answered: they weren't measured. They are still looked for inside the id in full, as on `main`, so this branch changes nothing for them, and the new cases pin that.
- **P9 (nit, on `main` before this branch): a line with a key twice is judged by its last value alone.** Not fixed here. A follow-up, recorded in the journal's next steps: refuse a line whose JSON repeats a key. With P1, a repeated `reqId` written after the generator's is refused anyway, since pino writes a line's own fields after its bindings.

**The general review:**
- **G1 (must-fix): the journal's heading failed `journal_check`, and the entry claimed it passed.** Fixed by this branch (the top of this plan). Every check named in the journal's entry was run at the commit before the claim was written.
- **G2 (should-fix): block 1.1 called `main` red at `f00705b`, and the fix merged.** Fixed: green on its second attempt, and the fix in progress.
- **G3 (should-fix): `sunday` was stated as fact.** Fixed: "almost certainly".
- **G4 (should-fix): T58's audit row didn't record the narrowing.** Fixed: the row records it, and the entry names T58.
- **G5:** as P3.
- **G6 (should-fix): 12 could be lower.** Answered in section 3, with the numbers, for the founder.
- **G7 (should-fix): the planted mistakes and the probe were only in the session's scratch folder.** Fixed: they are on `evidence` (section 6). The probe's patch was recovered from the session's own record of the command that applied it.
- **G8 (should-fix): the records read as if the whole run tested this change.** Fixed: the probe's run is named as `main`'s, and this branch's own run is separate (section 6).
- **G9 (should-fix): nothing pinned the kept-back values and tokens inside a well-formed id.** Fixed (sections 4 and 5).
- **G10 (nit): the 11-character boundary was untested.** Fixed: `Elevenchars` (sections 4 and 5).
- **G11 (nit): section 4 described a run cut at both ends that no case had.** Fixed: `xxnsetatthepiexx`, and the wording.
- **G14 (nit): the form check was said to cover a header-taken id of any form.** Fixed: section 2 says a header of the same form is `logging.test.ts`'s to catch.
- **G15 (nit): a comment of 121 columns.** Fixed.
- **G16 (nit): the journal pointed at step (11) for the push's later PR.** Fixed.
- **G17 (nit, before this branch): block 1.2's "PRs:" line stops at #151.** Fixed: it now points to the paragraphs that list every merge, and, after the second review's R3, to step 11 (z) (9) for #168.

## 8. The review of PR #173's first commit (`ce6778a`)

A fresh reviewer read `ce6778a` at full depth, with the diff and the sources. It found no way for a real leak to pass that `main`'s check would have caught, and confirmed in Fastify 5.12.7 that every request id goes through the wrapper. Nothing must-fix. Each finding is fixed in the second commit or answered.
- **R1 (should-fix): the T58 audit row's new sentence sat after the row's closing pipe,** in a sixth cell the rendered table drops. Fixed: it is inside the Notes cell.
- **R2 (should-fix): section 3's safety claim said more than its test.** A header of another name (`requestIdHeader: "x-trace-id"`) and a counter of the id's form for `requestId` both passed `logging.test.ts`. Fixed: the test checks the built app's generator is `requestId` itself and that its ids are random (section 2), and both are planted mistakes (section 5: 22 and 23).
- **R3 (nit): block 1.2's "PRs:" line claimed a paragraph for #168, which has none.** Fixed: it points to step 11 (z) (9).
- **R4 (nit): the id's alphabet and one strictening weren't pinned.** Fixed: an id with `-` and `_`, one with a space, and a short text inside an id (section 4; section 5: 19 to 21).
- **R5 (nit): the PR was opened 19 seconds after `ci` started on `ce6778a`, before it was green** (CLAUDE.md, "How you work", step 6). Answered: a slip, recorded in the journal's entry for the second commit. `ci` passed at `ce6778a` (run 46605095357), and the founder's card waits for `ci` at the last push.
- **R6 (nit): wording.** Fixed: the T58 row says the narrowing is to be put to the founder on PR #173's card, since no card existed at the first commit; the PR's description says a short text can no longer fail the check this way, not that it can't fail; section 2 says the id inside a text is found with cuts.
