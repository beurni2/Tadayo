# The log check refuses a line that writes a key twice (api lane, B2)

Branch `api/b2-log-repeated-key`, from `main` at `3da962a` (PR #173). A follow-up from the first review of PR #173 (`docs/plans/api-b2-log-request-id.md` section 7, finding P9). Tests and records only: `tests/src/privacy/scanner.ts`, `tests/src/privacy/scanner.test.ts` and documents. No code the API runs, no contract, migration or workflow file, so nothing on `dev` changes.

## 0. What is wrong

The privacy matrix's log check (`tests/src/privacy/scanner.ts` `logProblems`, T52 and T16; the outside audit's A14) reads each line of the API's log with `JSON.parse` and then looks at every value the parsed object holds. `JSON.parse` keeps only the last value of a key an object writes twice and drops the others, so a value written before another of the same name is never read.

pino writes a line in this order (`node_modules/pino/lib/tools.js` `_asJson`, pino 10.4.0): its level and time, then the logger's bindings (a child's, such as Fastify's `reqId`), then the line's own fields, then its message. A binding and a line's own field of the same name are both written, the binding first. So a later change that bound a caption under a name the request line also writes, for example `request.log.child({ op: caption })`, would put the caption in every line of that request, and the check would read only the line's own `op` and pass it. `services/api/src/logging.ts` blanks a binding whose key is on its list or holds a content word (`redactBindings`, `redactLine`), but `op`, `preflight`, `status`, `ms`, `reqId` and `trouble` are keys a line keeps (`redacted` is false for each), so a binding under one of those is written as it is.

Nothing in the API writes such a line today: the new check found no repeated key in any line of a whole local `privacy` run (section 5). The gap is in the check, not in a log.

## 1. The change

- `repeatedKey(text)`: walks the line's JSON text once. For each object it keeps the keys read so far, each decoded as JSON reads it (so `"op"` and `"\u006fp"` are the same key), and returns the path of the first key written twice (`$.op`, `$.err.type`, `$.trouble[1].code`, as `strings` writes paths), or `undefined`. It runs only on a line that `JSON.parse` has read, so every string in it ends; it skips each string's escapes, and reads a string as a key only where an object expects one (after `{` or after a `,` inside an object). The same key in two objects, an object inside another, an array's objects, or text inside a string that looks like keys is no repeat.
- `logProblems`: a line with a repeated key fails with "a key written twice at <path>", whatever its values are, alongside every other problem it has.

This only adds a refusal; it narrows nothing (T58).

## 2. Why refuse, not read every value

Reading every value of the text, the dropped ones too, would also close the gap, but a line that writes a key twice is already something the API doesn't do, and refusing it is simpler and stricter: it fails the matrix even when the dropped value is harmless (a `msg` field blanked to `[redacted]` and the line's message after it), so a later change that writes such lines is seen and decided on, not passed by chance.

## 3. Tests

`tests/src/privacy/scanner.test.ts`, "refuses a line that writes a key twice in one object, at any depth and in any spelling, since JSON.parse keeps only the last value and the check would never read the earlier one (PR #173's review, P9)":
- a real pino line, through Fastify's logger: a child bound to a club's name under `op`, then a request line with its own `op`. The line holds the name, `JSON.parse` gives `getHealth`, and the check now fails it at `$.op`. On `main`'s check it passed with no problem (section 5).
- refused, each with its exact problem list: a message after a field of its name (as `redactLine` and pino write it), a key twice inside an error, inside an array's first and second objects, a key twice with one spelling as JSON escapes it, a request's id written before the generator's, and a key twice around an object inside.
- passed, each with no problem: one key in an array's objects, one key at two depths, keys inside a string with escaped quotes and a string that ends in a backslash, an escaped quote before a comma inside a string (`"trouble":"\",\"op"`: read as the string's end, `"op"` would look like a key written twice), an empty object and array, a key in an object and in the object inside it, a value spelled as a key of its object, one value twice in an array.

## 4. Planted mistakes

`breakages.py` (on `evidence`, section 5) plants one mistake at a time in `repeatedKey` or its call, runs `scanner.test.ts`, and restores the file, checking its hash: the call removed, keys compared as written, escapes not skipped, a key's value read as a key, an array's strings read as keys, leaving an object without going back to the one around it, one set of keys for an object and every object inside it, an object's first key not read, an array's index not counted, a path without the index; and the end-of-string guard removed, which is expected to survive, since `JSON.parse` has read the text and every string in it ends.

And one mistake in the API's own code, run through the whole `privacy` suite: `requestLine` (`services/api/src/logging.ts`) writes its line through a child bound to `status`, so each request line writes `status` twice. The matrix's log test must fail on it.

## 5. Runs and evidence

On `evidence` under `api/b2-log-repeated-key/<the first commit's short sha>/`, with the scripts:
- `tests-first.log`: `main`'s scanner (`3da962a`) with the new test: it failed, `expected [] to deeply equal [ 'a key written twice at $.op' ]`; the real pino line holding the club's name passed `main`'s check with no problem.
- `privacy.log`: one whole local `privacy` run of this branch's code (Postgres 16 made like `ci`'s): 18 files, 557 tests passed. No line the matrix collected writes a key twice. That run's `scanner.test.ts` lacked the passed case "an escaped quote before a comma inside a string", added after the planted mistakes' first run; `scanner.test.ts` alone passed with it (116 tests).
- `breakages-run1.log` and `breakages.log`: the planted mistakes of section 4, in a detached scratch worktree of `main` holding this branch's two test files. At the first run 9 of 11 caught; "escapes not skipped" survived, because the test's only escaped quotes happened to realign the misread, so the escaped-quote case was added. At the second run 10 of 11 caught; the end-of-string guard's removal survived, as expected.
- `api-mistake.log`: the API mistake of section 4, through the whole `privacy` suite in the same worktree with its own installed packages: 28 of 557 tests failed, all in `matrix.test.ts`, and every problem printed was "a key written twice at $.status"; `logging.ts` restored, its hash checked.

## 6. Review

A fresh reviewer at full depth (a privacy check: the founder's rule of 2026-11-11 keeps privacy work at full depth), its findings fixed or answered in the PR; then the founder's card.
