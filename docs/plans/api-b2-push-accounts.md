# api/b2-push-accounts: the reveal push reaches only the accounts the founder lists

B2 · api lane, for spike S4's run on `dev` (`docs/plans/api-b2-spike-push.md`, section 3). The founder asked the api
lane at 19:10 UTC on 2026-11-30 to keep working on what doesn't have to wait, after its reply that S4's push-on PR
would get a card of its own when the ios lane's push build is near.

Sources: `docs/plans/api-b2-spike-push.md` sections 2.1 to 2.3 and 3 (PR #159's first review, P7); spec 21; T9, T36,
T37, T52, T56; ADR-021 (no script or seed touches the founder's account); CLAUDE.md, "Ask me first" (no notification
to real people without the founder's yes); `services/worker/src/push.ts`, `start.ts` and `main.ts`;
`db/migrations/0003_people_and_clubs.sql` (`app.users.auth_subject`, Supabase Auth's user id, the token's `sub`).

## 0. Why, and why now

With `TADAYO_PUSH=apns`, the worker pushes every account registered on `dev` that reads a day that opens, and the dev
clock moves every club's days at once. S4's plan says the spike's PR first limits the sender to the founder's own
registrations on `dev` (section 3, step 2). Turning the push on has to wait for the ios lane's push build; the limit
doesn't, because with `TADAYO_PUSH=none`, as `dev` has it, the worker reads no limit and sends nothing. So it is built
now, on its own, and merging it changes nothing on `dev`. Turning the push on stays a later PR of its own, on a card of
its own (section 4).

## 1. The setting: `TADAYO_PUSH_ACCOUNTS`

- Read only when `TADAYO_PUSH` is `apns`, and then required: unset or empty, the worker stops before it sweeps or
  connects, as for a missing APNs key. With `none` it isn't read at all, so a value left behind stops nothing.
- Its value: the Supabase Auth user ids whose sign-ins the reveal push may reach, separated by commas, with spaces
  around each allowed. Each is a UUID as Supabase shows it (8-4-4-4-12 hexadecimal digits, either case; kept in lower
  case, as Postgres prints a `uuid`). One to six of them: a club holds six people at most, and the founder lists only
  their own accounts. Anything else stops the worker with a message that names no value (the value identifies the
  founder's accounts).
- Where it lives: a Fly secret on `tadayo-api-dev`, set by the founder, never in `fly.toml`, the repository, the
  journal, a log line or a PR (it names the founder's accounts; CLAUDE.md, "no personal data"; T56). The worker never
  prints it, only how many ids it holds, and never sends it to Postgres: it compares the readers' subjects with the
  list itself (sections 2 and 3), so no Postgres log of a statement's parameters can hold it.
- Why the Supabase Auth id and not the app's account id: the founder can read it in Supabase's dashboard
  (Authentication, Users, the row of the address they sign in with, "User UID") without a script reading their account
  (ADR-021), and the server already keeps it as `app.users.auth_subject`.

## 2. The plan leaves out every reader who isn't listed

`planDay` (`services/worker/src/push.ts`) takes the day's readers by the read predicate (`dayReaders`, T9, T36) and
then keeps only those whose `app.users.auth_subject` is listed, in the readers' order, before it locks their devices
(`lockDevicesOf`). `listedReaders` reads the readers' rows alone and compares their subjects with the list in the
worker. A reader left out gets no delivery row, and no device of theirs is read or locked. The limit can only narrow
T9's answer, never widen it, twice over: the query reads only the readers' rows, and the filter walks only the
readers, so a listed account that doesn't read the day is never planned. The day's plan returns how many readers it
left out (`limited`), and the pass's line says so in a count, never an id (T52):
`worker: left out 3 readers TADAYO_PUSH_ACCOUNTS doesn't list`.

## 3. The decision checks the list again

A delivery planned under one list can be decided under another: the setting changes only with a restart, and the
rows outlive it. So `decideDelivery` reads the recipient's `auth_subject` with the account's row it already locks
(`FOR NO KEY UPDATE`), and, once the domain has decided (a closed day, a removed device, a drop gone keep their own
codes, and a deleting account keeps `account`), a delivery that would be sent or held for quiet hours to a recipient
who isn't listed (a deleted account's subject is null, so never listed) ends as `skipped`, outcome `limited`, with
nothing sent and nothing counted as a failure. A `sending` delivery whose lease lapsed is claimed and decided again
by the same code.

A day is planned once (S4's plan, section 2.1), so a reader left out of a day's plan stays out of it even if a later
list names them: the list is set before the push is turned on (section 4).

## 4. What this PR doesn't do, and what comes next

- `fly.toml` keeps `TADAYO_PUSH = "none"`, and `tools/ops/src/deploy-files.test.ts` keeps checking it. Its comment
  names `TADAYO_PUSH_ACCOUNTS`, and nothing in it sets it: `[env]`'s keys are held to `ENV_NAMES`, and the test now
  checks that no part of `fly.toml` assigns it, its key quoted or not; the `Dockerfile`'s existing check, which refuses
  any `TADAYO_PUSH`, covers it there.
- Next, when the ios lane's push build is near, and only on the founder's yes on a card of its own: the founder sets
  the Fly secret `TADAYO_PUSH_ACCOUNTS` on `tadayo-api-dev`; then a PR of its own sets `TADAYO_PUSH = "apns"` in
  `fly.toml`, whose deploy starts the worker with both. If the secret were missing, that deploy's worker would stop
  at its start with `worker: TADAYO_PUSH_ACCOUNTS isn't set`, so the secret comes first.
- Then S4's run as its plan's section 3 says.
- Not here: anything for `prod` (whose push is decided at Gate D, `docs/LIMITATIONS.md`); a route, a table or a
  migration; the APNs sender.

## 5. Tests first

Written before the code. The unit and start tests were run on `main`'s code and failed there (5 failed; the start
test with `none` passed, as it should before and after); the Postgres tests were written first and run against the
new code:

- `services/worker/src/push.test.ts` (unit, new): the parser takes one id, two with spaces, upper case (kept lower)
  and six; refuses unset, empty or only spaces, a lone comma, an empty entry, a UUID with braces, no dashes, a
  character too many or a letter past `f`, another separator, an app id or an address, and seven ids; and no
  refusal's message holds the value.
- `services/worker/src/start.test.ts`: with `apns` and the APNs key good, a missing, empty or malformed
  `TADAYO_PUSH_ACCOUNTS` stops the worker before it connects, echoing nothing; with `none`, a malformed one stops
  nothing.
- `tests/src/db/worker-push.test.ts` (Postgres), on Ana's day, which Ana, Ben and Cleo read and Dan, who has a phone
  and no club, doesn't: a list of Ana's id, in capitals, and Dan's plans Ana's delivery alone, counts two readers left
  out, sends to Ana's phone alone and prints the count; a list of Dan's alone plans nothing and counts three; a
  delivery planned for Ben, decided under a list of Ana's alone, ends `skipped` `limited` with nothing sent and
  nothing counted, and so does one that would have been held for quiet hours; and, added in the review (G2),
  deliveries planned under a list of all three and decided under a list of Ana's alone keep the domain's own codes:
  `account` (Cleo deleting), `unregistered` (Ben's phone removed), `unreadable` (the drop removed) and `closed` (no
  pass until the close). The other tests list every account, so they keep testing what they tested.
- `tests/src/db/push-matrix.test.ts`: every role's account listed, so the matrix still judges the read predicate
  alone.

## 6. Deliberate breakages

Each a small change in a scratch worktree, each caught by the named test (`breakages.py`, on `evidence` with its
runs):
1. the plan keeps every reader (the filter removed): the Postgres test of Ana and Dan;
2. the plan keeps every listed account, reader or not, both narrowings widened (the query reads every account's row,
   and the filter walks them): the same test (Dan would be planned), and the other tests that list every account;
   each narrowing removed alone must survive, as the other still holds (the first run planted them one at a time, as
   12 entries, and both survived, which is how the two-layer entry came to be);
3. the plan's count of readers left out is 0: the same test;
4. the decision's check removed: the delivery decided under a list without Ben;
5. the decision checks only a send, not a hold: the quiet-hours test;
6. the parser keeps the case as given: the unit test of capitals, and the Postgres test with Ana's id in capitals;
7. the parser drops the six-id bound: the six-and-no-more test and the start test of seven;
8. the parser drops empty entries: the refusal test;
9. the refusal holds the value: the refusal test and the start test;
10. `start.ts` never reads the list: the start test of a missing list;
11. `start.ts` reads the list with `none` too: the start test with `none`;
12. the decision checks the list before the day's close: the review's test of the domain's own codes (G2);
13. the decision checks the list before the domain's rules: the same test.

## 7. Review

Push and notifications are privacy and security work (S4's plan, section 0), so the review is at full depth: fresh
reviewers by lens (privacy and security, the worker's transactions, the records), each finding put to a refuter, every
finding fixed or answered in the PR, the breakages run again at the last head.

As run on PR #171 at `df45f31`: a fresh general reviewer found eight (G1 to G8), all confirmed by a refuter (six
real, two partly) and all fixed in the second commit: the shared block's head of `main` (G1); a test that the
domain's skips win over the list (G2); the list sent to Postgres as a bind parameter, now compared in the worker (G3);
a stale test count (G4); two items `docs/PROGRESS.md` dropped (G5); this plan's sections 4 and 5 saying more than the
tests do (G6); `docs/plans/B0.md`'s S4 needs (G7); the pass's line, comments and line lengths (G8). A fresh privacy
and security reviewer found none; its two points (the same bind parameter; the lapsed lease and the deleted account,
untested branches of the same code) are answered in the PR.
