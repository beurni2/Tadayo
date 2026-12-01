# The log check refuses a line that writes a key twice (api lane, B2)

Branch `api/b2-log-repeated-key`, PR #174, from `main` at `3da962a` (PR #173). A follow-up from the review of `e5ea2fe`, the commit PR #173 was made from (`docs/plans/api-b2-log-request-id.md` section 7, "The reviews of `e5ea2fe`", finding P9). PR #174's first review (section 7) added a second gap the check had from before: a key below a line's top level was never read. Tests and records only: `tests/src/privacy/scanner.ts`, `tests/src/privacy/scanner.test.ts` and documents. No code the API runs, no contract, migration or workflow file, so nothing on `dev` changes.

## 0. What is wrong

The privacy matrix's log check (`tests/src/privacy/scanner.ts` `logProblems`, T52 and T16; the outside audit's A14) reads each line of the API's log with `JSON.parse` and then looks at every value the parsed object holds. `JSON.parse` keeps only the last value of a key an object writes twice and drops the others, so a value written before another of the same name is never read.

pino writes a line in this order (`node_modules/pino/lib/tools.js` `_asJson`, pino 10.4.0): its level and time, then the logger's bindings (a child's, such as Fastify's `reqId`), then the line's own fields, then its message. A binding and a line's own field of the same name are both written, the binding first. So a later change that bound a caption under a name the request line also writes, for example `request.log.child({ op: caption })`, would put the caption in every line written through that child, and the check would read only the line's own `op` and pass it. `services/api/src/logging.ts` blanks a binding whose key is on its list or holds a content word (`redactBindings`, `redactLine`), but `op`, `preflight`, `status`, `ms`, `reqId` and `trouble` are keys a line keeps (`redacted` is false for each), so a binding under one of those is written as it is.

Nothing in the API writes such a line today: the new check found no repeated key in any line of a whole local `privacy` run (section 5). The gap is in the check, not in a log.

**Keys below the top level (PR #174's review of `9b5cddb`, F2).** The check read every value of a line (`strings`, which yields values only) and the top level's keys (`LOG_KEYS`), but no key below the top level. `{…,"op":{"Saturday People":1},…}` passed with no problem where `"op":"Saturday People"` fails. `services/api/src/logging.ts` `redact` keeps a key such as a club's name (`redacted` is false for it), so a later `log.info({ trouble: { [name]: … } })` would be written whole. `err` is safe, since `safeError` writes only `{ type, code }`. This predates the slice; like P9, it is in the check, not in a log.

## 1. The change

- `repeatedKey(text)`: walks the line's JSON text once. For each object it keeps the keys read so far, each decoded as JSON reads it (so `"op"` and `"\u006fp"` are the same key), and returns the path of the first key written twice (`$.op`, `$.err.type`, `$.trouble[1].code`, as `strings` writes paths), or `undefined`. It runs only on a line that `JSON.parse` has read, so every string in it ends; it skips each string's escapes, and reads a string as a key only where an object expects one (after `{` or after a `,` inside an object). The same key in two objects, an object inside another, an array's objects, or text inside a string that looks like keys is no repeat.
- `logProblems`: a line with a repeated key fails with "a key written twice at <path>", whatever its values are, alongside every other problem it has.
- `innerKeys(value)` (PR #174's review, F2): yields each key of every object below the line's top level, with the path of the object that holds it (`$.trouble`, `$.err.list[0].x`). `logProblems` reads each such key with the same checks as a value (text people wrote, a kept-back value, a request's or answer's token, a JSON Web Token, `NEVER_VALUE`), and names the object: "text people wrote in a key of $.trouble (T52)". The top level's keys are `LOG_KEYS`' words or refused already.
- `repeatedKey` is no longer exported: only `logProblems` calls it (F6).

This only adds refusals; it narrows nothing (T58).

## 2. Why refuse, not read every value

Reading every value of the text, the dropped ones too, would also close the gap, but a line that writes a key twice is already something the API doesn't do, and refusing it is simpler and stricter: it fails the matrix even when the dropped value is harmless (a `msg` field blanked to `[redacted]` and the line's message after it), so a later change that writes such lines is seen and decided on, not passed by chance.

**Keys below the top level are read, not refused (F2).** The review preferred refusing any object below the top level other than `err` with `type` and `code`, the one nested shape the API writes today, and accepted reading every key as the alternative. Reading is chosen: a key is then held to exactly what a value is held to, by the same checks, so the check's promise ("no string anywhere in the line holds text people wrote", and the rest) becomes true of keys with no second rule to keep in step with `logging.ts`. A shape rule would have to be widened each time the API logs a new nested field, and a check that is edited to let shapes through is one step from being loosened (T58). A repeated key is refused instead because it is ambiguous by nature (JSON readers disagree on which value wins) and reading every dropped value would take a second reader of the whole text; a nested key is an ordinary part of JSON that `JSON.parse` already gives.

## 3. Tests

`tests/src/privacy/scanner.test.ts`, "refuses a line that writes a key twice in one object, at any depth and in any spelling, since JSON.parse keeps only the last value and the check would never read the earlier one (PR #173's review, P9)":
- a real pino line, through Fastify's logger: a child bound to a club's name under `op`, then a request line with its own `op`. The line holds the name, `JSON.parse` gives `getHealth`, and the check now fails it at `$.op`. On `main`'s check it passed with no problem (section 5).
- refused, each with its exact problem list: a message after a field of its name (as `redactLine` and pino write it), a key twice inside an error, inside an array's first and second objects, a key twice with one spelling as JSON escapes it, a request's id written before the generator's, a key twice around an object inside; and from PR #174's review (F1), a key twice after a string that ends in an escaped backslash (`"trouble":"x\\"`) and a key twice after an array (`"trouble":["unreachable"]`), each of which a plausible misreading of the text passes.
- passed, each with no problem: one key in an array's objects, one key at two depths, keys inside a string with escaped quotes and a string that ends in a backslash, an escaped quote before a comma inside a string (`"trouble":"\",\"op"`: read as the string's end, `"op"` would look like a key written twice), an empty object and array, a key in an object and in the object inside it, a value spelled as a key of its object, one value twice in an array.

"reads a key below a line's top level as it reads a value, and names the object that holds it (PR #174's review of 9b5cddb, F2)": a club's name as a key of `$.trouble` and of `$.err.list[0].x`, each with its exact problem list; a kept-back value, a request's token, a bearer JSON Web Token and a URL as keys, each found and named; and the error's own shape, `{"type":"PostgresError","code":"57014"}`, with no problem.

## 4. Planted mistakes

`breakages.py` (on `evidence`, section 5) plants one mistake at a time in `repeatedKey` or its call, runs `scanner.test.ts`, and restores the file, checking its hash: the call removed, keys compared as written, escapes not skipped, a key's value read as a key, an array's strings read as keys, leaving an object without going back to the one around it, one set of keys for an object and every object inside it, an object's first key not read, an array's index not counted, a path without the index; and the end-of-string guard removed, which is expected to survive, since `JSON.parse` has read the text and every string in it ends.

From PR #174's review: (a) a backslash skipping the next character only before a quote, (a′) a quote ending the string unless a backslash is just before it, (b) `]` not going back to the container around it (F1); and in reading keys (F2): keys not read, a key not looked at for text people wrote, only the objects one level below the top read, an array's objects not read, an array's index left out of the path, and the problem naming the key itself instead of the object that holds it.

And one mistake in the API's own code, run through the whole `privacy` suite: `requestLine` (`services/api/src/logging.ts`) writes its line through a child bound to `status`, so each request line writes `status` twice. The matrix's log test must fail on it.

And for F2, one leak in the API's own code, run through the whole `privacy` suite: `requestLine` writes each value of the request's body as a key of `trouble`, which `redact` keeps. The matrix must fail on it, naming a key of `$.trouble`.

## 5. Runs and evidence

Each log's header names the commit and the hash of the diff or of the files it ran (PR #174's review, F4).

On `evidence` under `api/b2-log-repeated-key/9b5cddb/`, the first commit's, with the scripts:
- `tests-first.log`: `main`'s scanner (`3da962a`) with the new test's first form (66 lines; its failing first assertion, the real pino line, is the committed test's): it failed, `expected [] to deeply equal [ 'a key written twice at $.op' ]`; the real pino line holding the club's name passed `main`'s check with no problem. Its header records the test's diff stat only.
- `privacy.log`: one whole local `privacy` run of this branch's code (Postgres 16 made like `ci`'s): 18 files, 557 tests passed. No line the matrix collected writes a key twice. That run's `scanner.test.ts` lacked the passed case "an escaped quote before a comma inside a string", added after the planted mistakes' first run; `scanner.test.ts` alone passed with it (116 tests). Its header holds the diff's hash, which the review reproduced.
- `breakages-run1.log` and `breakages.log`: the planted mistakes of section 4's first paragraph, in a detached scratch worktree of `main` holding this branch's two test files. At the first run 9 of 11 caught; "escapes not skipped" survived, because the test's only escaped quotes happened to realign the misread, so the escaped-quote case was added. At the second run 10 of 11 caught; the end-of-string guard's removal survived, as expected.
- `api-mistake.log`: the API mistake of section 4, through the whole `privacy` suite in the same worktree with its own installed packages: 28 of 557 tests failed, all in `matrix.test.ts`, and every problem printed was "a key written twice at $.status"; `logging.ts` restored, its hash checked.

On `evidence` under `api/b2-log-repeated-key/<the second commit's short sha>/`, the round-1 fix's, with the scripts, each header holding the hashes of `scanner.ts` and `scanner.test.ts` as run (`8d8ca573…` for the committed test file):
- `tests-first.log`: `main`'s scanner (`3da962a`) with the committed test file: the repeated-key test failed at its first assertion, `expected [] to deeply equal [ 'a key written twice at $.op' ]`.
- `keys-first.log`: the first commit's scanner (`9b5cddb`) with the committed test file: the keys test failed at its first assertion, `expected [] to deeply equal [ "text people wrote in a key of $.trouble (T52)" ]`.
- `breakages.log`: the 20 planted mistakes of section 4, in the scratch worktree holding the committed `scanner.ts` and `scanner.test.ts` (diff against `main` hashed in its header): 19 caught, the end-of-string guard's removal surviving, as expected.
- `privacy.log`: one whole local `privacy` run of the committed code (Postgres 16 made like `ci`'s; the diff's hash in its header): 18 files, 558 tests passed in 1618 s. No line the matrix collected writes a key twice, and no key below a line's top level holds what the checks look for.
- `api-mistake-keys.log`: one leak planted in the API's own logging for F2, through the whole `privacy` suite in the scratch worktree: `requestLine` writes each value of the request's body as a key of `trouble` (`{"<a caption>":"caption"}`), which `redact` keeps, since it blanks by key name. 27 of 558 tests failed, all in `matrix.test.ts`, and every problem printed was a key of `$.trouble` holding text people wrote, a kept-back value or a request's or answer's token; `logging.ts` restored, its hash checked. Not run on the first commit's check, which passes such a line (`keys-first.log`).
- `format.log`, `lint.log`, `typecheck.log`, `copy-lint.log`, `unit.log`, `tools-tests.log`: passed.

## 6. Review

A fresh reviewer at full depth (a privacy check: the founder's rule of 2026-11-11 keeps privacy work at full depth), its findings fixed or answered in the PR; then the founder's card.

## 7. The review of `9b5cddb` (PR #174, round 1)

A fresh reviewer at full depth found nothing must-fix: `repeatedKey` agreed with a JSON reader of its own on 600,000 generated lines, and the gap is closed. Two should-fix findings and four nits, each fixed in the second commit:
- **F1 (should-fix): two plausible misreadings passed every case.** A backslash skipping only before a quote (and the classic form, a quote ending the string unless a backslash is just before it) misses a key twice after a string ending in an escaped backslash; `]` not going back to the container around it misses a key twice after an array. Fixed: the two refused cases (section 3), and the three mistakes in `breakages.py`, each caught (section 5).
- **F2 (should-fix): keys below a line's top level were never read** (section 0), and `logProblems`' docstring said no string anywhere in the line holds text people wrote. Fixed by reading each such key with a value's checks (`innerKeys`, section 1) and the docstring now saying so; the review's preferred fix, refusing nested objects but `err`, is answered in section 2. The new test failed on the first commit's check (section 5), six planted mistakes in reading keys are each caught, and one leak planted in the API's own logging, a caption as a key of `trouble`, failed the matrix.
- **F3 (nit): where P9 came from.** P9 is in section 7 of PR #173's plan, "The reviews of `e5ea2fe`", not its section 8. Fixed: the test's name, `repeatedKey`'s docstring, this plan and the journal say "PR #173's review of `e5ea2fe`".
- **F4 (nit): the tests-first evidence was worded more strongly than it shows.** The first `tests-first.log` ran the test's first form. Fixed: section 5 says so, the round-1 runs used the committed test file, and every round-1 log's header holds the hashes of the files it ran.
- **F5 (nit): section 0's example.** A child's binding is in the lines written through that child, not in every line of the request. Fixed.
- **F6 (nit): tidy-ups.** `logProblems`' docstring line rewritten within 120 columns; the test's comment cites pino's `_asJson`; `repeatedKey` no longer exported.
