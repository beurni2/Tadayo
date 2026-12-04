# The reveal push turned on for `dev`, for spike S4's run (`api/b2-push-on-dev`, PR #185)

PR #185 replaced PR #184 (`api/b2-push-on`), closed unmerged because its third commit changed a line of an earlier
journal entry, which `journal_check` refuses; the commits are the same. Step 11 (x) (3) of the api lane's block
(`docs/JOURNAL.md` section 1.2): spike S4's run on `dev` with the founder (`docs/plans/api-b2-spike-push.md` section 3).
The server's halves are merged (PR #120, device registration; PR #159, the reveal push; PR #171, the accounts it may
reach), and so is the ios lane's (PR #183, the app's registration, its removal at logout and a tapped push's club),
whose TestFlight build 12.1 the ios lane uploaded from `main` at 05:12 UTC on 2026-12-04 (`ios-release` run
47270226161), with the founder's steps; App Store Connect processes a build before TestFlight shows it.

## 1. The change

- `fly.toml`: `TADAYO_PUSH = "apns"` (was `"none"`), its comment saying what `apns` reads. `dev`'s worker then sends
  the reveal push through Apple's APNs, with the Fly secrets `APNS_KEY_ID`, `APNS_KEY_P8` and `APPLE_TEAM_ID` (set by
  the founder on 2026-11-23), to the accounts the Fly secret `TADAYO_PUSH_ACCOUNTS` lists and to no other
  (`docs/plans/api-b2-push-accounts.md`).
- `tools/ops/src/deploy-files.test.ts`: the `[env]` test expects `apns`. It still holds `[env]` to its names, the image
  free of `TADAYO_PUSH` (the `Dockerfile`), and `fly.toml` free of any assignment to `TADAYO_PUSH_ACCOUNTS`. Since the
  review, the test of secrets also refuses `APNS_KEY_ID`, `APNS_KEY_P8`, `APPLE_TEAM_ID`, a PEM header, the header in
  base64 and the start of a P-256 key's body in base64 outside `fly.toml`'s comments (it named none of the APNs key's
  settings before).
- Two test comments that said `none` is what `fly.toml` sets for `dev` now say it was, before this change
  (`services/worker/src/start.test.ts`, `tests/src/db/startup.test.ts`).
- Nothing else: no code, route, table or migration; `prod` has no worker and no push (Gate D decides,
  `docs/LIMITATIONS.md`).

This is the one value the check newly allows (T58): a deploy of `dev` whose worker pushes. It is the founder's to
approve, on a card of its own.

## 2. The order, before the merge

1. The founder installs the ios lane's S4 build and registers the phone in its Lab (`docs/plans/ios-b2-spike-push.md`
   section 5). Once the push is on, a day planned before the phone is registered has no phone to send to and is never
   planned again (`services/worker/src/push.ts` `planDay`, which writes the day's row before it reads the readers'
   phones). Under `none` nothing is planned, so a day already open at the deploy is planned then (section 3).
2. The founder sets `TADAYO_PUSH_ACCOUNTS` on `tadayo-api-dev` (Fly, the app's **Secrets** page). Its value is the
   founder's own Supabase Auth user id: in Supabase, `tadayo-dev`, Authentication, Users, search for the founder's own
   email address and copy that row's "User UID". Only that id: the list is the one thing between the push and another
   person, since the worker reaches every registered phone of each account it lists, and nothing checks whose an id
   is. Setting a secret restarts `dev`'s Machines unless it is staged; with `none` the worker reads no list, so the
   restart changes nothing.
3. The founder approves the PR on its card. The merge's hour matters: the worker's first pass with `apns` pushes at
   once for each open day the founder reads, unless `dev`'s quiet hours hold it (section 4), so a push may come within
   minutes of the deploy.

With `apns`, the worker stops at its start if the list isn't set, or isn't one to six ids separated by commas, or if
the APNs key doesn't read (`services/worker/src/apns.ts` `apnsKeyFrom`, which `start.ts` calls before it reads the
list): `APNS_KEY_ID` and `APPLE_TEAM_ID` must each be exactly ten capital letters and digits, with nothing after them
(a line break pasted with one stops the worker), and `APNS_KEY_P8` a P-256 private key in PEM. The founder set the
three on 2026-11-23, and no worker has read them on Fly yet. Each refusal names the setting and never its value.

## 3. What happens once it is merged

1. `deploy-dev` deploys `main` to `dev`'s API and worker, under a `dev` claim from the coordinator. The deploy is done
   only when its log says "the API and the worker run" (`deploy-branch`). A worker that stops at its start makes
   `deploy-dev` red, its smoke check reporting a crash, as on PR #118's merge (`docs/LIMITATIONS.md`, 2026-11-25), and
   a re-run of `deploy-dev` then passes with the worker stopped, since a deploy doesn't start a stopped Machine. Then,
   in order: which setting refused is read, from Fly's log of `tadayo-api-dev` or from the last 60 lines one `ops`
   `worker-scale --to started` prints when a start fails (on the founder's yes); the founder mends that one setting
   on Fly; and `worker-scale --to started` starts the worker again, on the founder's yes. Until it runs, `dev` makes
   no days and prepares no photos, for either lane.
2. The worker's lines are in Fly's log of `tadayo-api-dev`, which no session can read (`docs/LIMITATIONS.md`,
   2026-11-25), and `worker-scale` prints nothing for a start that holds. So right after the deploy the founder reads
   them on Fly (the app's log): the first line, that the worker sends the reveal push "to the 1 account
   TADAYO_PUSH_ACCOUNTS lists" (the count only, never the ids); then each pass's "worker: planned N reveal pushes",
   where N is at most the founder's registered phones times the open days they read, and "worker: left out M readers
   TADAYO_PUSH_ACCOUNTS doesn't list". S4's report records what the founder read. If a start fails, the deploy's log
   and `worker-scale`'s print the Machine's last lines too, which hold counts and ids, never the list.
3. At its first pass, the worker plans every day already open on `dev`'s clock, and pushes the founder's phone for each
   one the founder reads, outside quiet hours. From then on, whenever a day the founder reads opens on `dev`'s clock,
   it does the same, at most two a day (spec 21; T5, T36, T37). Every other account on `dev` is left out, counted,
   never named.
4. Spike S4's run, `docs/plans/api-b2-spike-push.md` section 3 and `docs/plans/ios-b2-spike-push.md` section 5: the
   api lane moves `dev`'s clock (`ops` `dev-clock`, on the founder's yes) to the 07:00 of a day the founder reads that
   hasn't opened yet, in its club's zone (New York in S4's plan, the founder's zone too), where quiet hours hold the
   push to 08:00; the push arrives, previews off, and a tap opens that club and day. `dev`'s clock only moves forward,
   so S1's photo day may have opened on its own by then; the run then takes the next day the founder reads, and the
   founder adds a photo to one first if there is none. Before the run, the api lane reads the clock's lead again (`ops`
   `dev-clock` with no instant only reports it). Then the report, `docs/spikes/S4-push.md`, with the founder's reading
   of the worker's lines (item 2).
5. The push goes off again once S4's run has seen its push, unless the founder chose on the card to keep it on: the
   api lane opens a PR setting `TADAYO_PUSH = "none"`, with the `[env]` test's expectation, for the founder's yes
   (about 40 minutes with `ci`). The narrowest off switch, at once and with no PR, is the founder setting the list to
   `00000000-0000-0000-0000-000000000000`: a well-formed id that matches no account, so every planned delivery ends as
   `limited` while the worker keeps making days and preparing photos (the secret's change restarts the Machines).
   Stopping the worker (`ops` `worker-scale --to stopped`) stops the push too, but also the days and the photos.
   Removing the list stops the worker with the push: with `apns` every start would fail.
6. A `deploy-branch` deploys the branch's own `fly.toml`. One made before this merge deploys `none`, turning the push
   off until the next deploy of `main` (PR #176's branch is one, until `main` is merged into it); and once the PR back
   to `none` has merged, one made while `apns` was on `main` turns the push back on, without the founder's yes, until
   the next `deploy-dev`. So before each `deploy-branch` the api lane compares the branch's `TADAYO_PUSH` with
   `main`'s, and once the push is off the founder can set the list to the zero id, so that such a mistake reaches
   nobody.

## 4. On `dev`, the push keeps `dev`'s time, not real time

Quiet hours, the day the budget counts and the push's expiry are all read from `dev`'s clock (T1, as everywhere:
`packages/domain/src/push/reveal.ts` `decideReveal`, `quietUntil`, `quietFrom`, `budgetDay`), and `dev`'s clock leads
real time, by 65366 seconds (18 h 09 min) since spike S5's run, as block 1.1 records it (re-read before S4's run). So
on `dev` they keep the founder's nights in `dev`'s time only. The figures below are for a phone in New York's zone, the
zone of S4's club; a phone elsewhere has its quiet hours in its own zone, still on `dev`'s clock.

- With today's lead, `dev`'s quiet hours, 23:00 to 08:00, are about 04:50 to 13:50 in real New York time.
- A day that opens at 07:00 New York on `dev`'s clock is held to 08:00 there, about 13:51 real time: an afternoon
  push.
- A deploy, a start of the worker or a move of the clock pushes at once for each open day the founder reads, unless
  `dev`'s quiet hours hold it: a merge in the real evening or night pushes within minutes of the deploy.
- After S4's run moves the clock, the lead changes: each later day the founder reads pushes at the run's real time of
  day plus one hour, until the push goes off. A run at 22:30 real time would push at about 23:30 every day.
- Apple reads the push's expiry (`apns-expiration`, the next 23:00 or the day's close on `dev`'s clock) as real time,
  so it is kept longer than meant by the lead (about 18 hours today; after S4's run, the new lead, which may be days):
  a phone that was off when it was sent can still receive it later, in the real night.
- Each move of `dev`'s clock past midnight starts a new budget day, so more than two pushes can land in one real day.
- Only a run at about 07:00 real time would line `dev`'s quiet hours up with the real ones.

None of this happens in the trial, which runs on `prod` with the real clock. On `dev` it is why the push goes off after
S4's run unless the founder chooses otherwise, and why the merge and S4's run are best made in the founder's daytime. If
a push comes at a bad hour meanwhile, the founder can turn Tadayo's notifications off in the iPhone's Settings.

## 5. Tests

`cd tools/ops && npx vitest run src/deploy-files.test.ts` (and the whole `unit` step): the `[env]` test fails on
`main`'s `fly.toml` with this test and passes with this change; the test of secrets fails if `fly.toml` sets any of the
APNs key's settings, or holds a PEM key, in clear or in base64, outside its comments. The worker's own tests of the
setting, the key and the list (`services/worker/src/start.test.ts`, `push.test.ts`) and the Postgres tests of the limit
(`tests/src/db/worker-push.test.ts`) are unchanged and run in `ci`. No test starts the whole worker with `apns`
(`tests/src/db/startup.test.ts` starts it with `none`), so the first whole start with `apns`, and the start line of
section 3, are on `dev`.
