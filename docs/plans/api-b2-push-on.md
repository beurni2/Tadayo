# The reveal push turned on for `dev`, for spike S4's run (`api/b2-push-on`)

Step 11 (x) (3) of the api lane's block (`docs/JOURNAL.md` section 1.2): spike S4's run on `dev` with the founder
(`docs/plans/api-b2-spike-push.md` section 3). The server's halves are merged (PR #120, device registration; PR #159,
the reveal push; PR #171, the accounts it may reach), and so is the ios lane's (PR #183, the app's registration, its
removal at logout and a tapped push's club), whose TestFlight build 12.1 the ios lane uploaded from `main` at 05:12 UTC
on 2026-12-04 (`ios-release` run 47270226161), with the founder's steps.

## 1. The change

- `fly.toml`: `TADAYO_PUSH = "apns"` (was `"none"`), its comment saying what `apns` reads. `dev`'s worker then sends
  the reveal push through Apple's APNs, with the Fly secrets `APNS_KEY_ID`, `APNS_KEY_P8` and `APPLE_TEAM_ID` (set by
  the founder on 2026-11-23), to the accounts the Fly secret `TADAYO_PUSH_ACCOUNTS` lists and to no other
  (`docs/plans/api-b2-push-accounts.md`).
- `tools/ops/src/deploy-files.test.ts`: the `[env]` test expects `apns`. It still holds `[env]` to its names, the image
  free of `TADAYO_PUSH` (the `Dockerfile`), and `fly.toml` free of any assignment to `TADAYO_PUSH_ACCOUNTS`. Since the
  review, the test of secrets also refuses `APNS_KEY_ID`, `APNS_KEY_P8`, `APPLE_TEAM_ID` and a PEM header outside
  `fly.toml`'s comments (it named none of the APNs key's settings before).
- Two test comments that said `none` is what `fly.toml` sets for `dev` now say it was, before this change
  (`services/worker/src/start.test.ts`, `tests/src/db/startup.test.ts`).
- Nothing else: no code, route, table or migration; `prod` has no worker and no push (Gate D decides, `docs/LIMITATIONS.md`).

This is the one value the check newly allows (T58): a deploy of `dev` whose worker pushes. It is the founder's to
approve, on a card of its own.

## 2. The order, before the merge

1. The founder installs the ios lane's S4 build and registers the phone in its Lab (`docs/plans/ios-b2-spike-push.md`
   section 5). A day that opens before the phone is registered is planned with no phone to send to, and is never
   planned again (`services/worker/src/push.ts` `planDay`, which writes the day's row before it reads the readers'
   phones).
2. The founder sets `TADAYO_PUSH_ACCOUNTS` on `tadayo-api-dev` (Fly, the app's **Secrets** page). Its value is the
   founder's own Supabase Auth user id: in Supabase, `tadayo-dev`, Authentication, Users, search for the founder's own
   email address and copy that row's "User UID". Only that id: the list is the one thing between the push and another
   person, since the worker reaches every registered phone of each account it lists, and nothing checks whose an id
   is. Setting a secret restarts `dev`'s Machines unless it is staged; with `none` the worker reads no list, so the
   restart changes nothing.
3. The founder approves the PR on its card.

With `apns`, the worker stops at its start if the list isn't set, or isn't one to six ids separated by commas, or if
the APNs key doesn't read (`APNS_KEY_P8` pasted wrong, say: `services/worker/src/apns.ts` `apnsKeyFrom`, which
`start.ts` calls before it reads the list). No worker has read the key on Fly yet. Each refusal names the setting and
never its value.

## 3. What happens once it is merged

1. `deploy-dev` deploys `main` to `dev`'s API and worker, under a `dev` claim from the coordinator. The deploy is done
   only when its log says "the API and the worker run" (`deploy-branch`). A worker that stops at its start makes
   `deploy-dev` red, its smoke check reporting a crash, as on PR #118's merge (`docs/LIMITATIONS.md`, 2026-11-25), and
   a re-run of `deploy-dev` then passes with the worker stopped, since a deploy doesn't start a stopped Machine. Then:
   the founder mends the secret on Fly, and `ops` `worker-scale --to started` starts the worker again, on the
   founder's yes. Until it runs, `dev` makes no days and prepares no photos, for either lane.
2. The worker's first line, in Fly's log of `tadayo-api-dev`, says it sends the reveal push "to the 1 account
   TADAYO_PUSH_ACCOUNTS lists" (the count only, never the ids). If a start fails, the deploy's log and `worker-scale`'s
   print the Machine's last lines too, which hold counts and ids, never the list.
3. At its first pass, the worker plans every day already open on `dev`'s clock, and pushes the founder's phone for each
   one the founder reads, outside quiet hours. From then on, whenever a day the founder reads opens on `dev`'s clock,
   it does the same, at most two a day (spec 21; T5, T36, T37). Every other account on `dev` is left out, counted,
   never named.
4. Spike S4's run, `docs/plans/api-b2-spike-push.md` section 3 and `docs/plans/ios-b2-spike-push.md` section 5: the
   api lane moves `dev`'s clock (`ops` `dev-clock`, on the founder's yes) to the 07:00 of a day the founder reads that
   hasn't opened yet, in its club's zone (New York in S4's plan, the founder's zone too), where quiet hours hold the
   push to 08:00; the push arrives, previews off, and a tap opens that club and day. `dev`'s clock only moves forward,
   so S1's photo day may have opened on its own by then; the run then takes the next day the founder reads, and the
   founder adds a photo to one first if there is none. Then the report, `docs/spikes/S4-push.md`, which also checks that
   the first pass planned deliveries for the founder's own phones alone.
5. The push goes off again once S4's report is written: a PR setting `TADAYO_PUSH = "none"`, with the `[env]` test's
   expectation, on the founder's yes (about 40 minutes with `ci`), unless the founder chose on the card to keep it on.
   Stopping the worker (`ops` `worker-scale --to stopped`) stops the push at once, but also the days and the photos.
   Removing the list isn't a way to turn it off: with `apns` the worker would stop at every start. A `deploy-branch` of
   a branch made before this merge deploys that branch's `fly.toml`, with `none`, so it turns the push off until the
   next deploy of `main` (PR #176's branch is one, until `main` is merged into it).

## 4. On `dev`, the push keeps `dev`'s time, not real time

Quiet hours, the day the budget counts and the push's expiry are all read from `dev`'s clock (T1, as everywhere:
`packages/domain/src/push/reveal.ts` `decideReveal`, `quietUntil`, `quietFrom`, `budgetDay`), and `dev`'s clock leads
real time, by 65366 seconds (18 h 09 min) since spike S5's run, as block 1.1 records it. So on `dev` they keep the
founder's nights in `dev`'s time only:

- With today's lead, a day that opens at 07:00 New York on `dev`'s clock is held to 08:00 there, which is about 13:51
  in real New York time: an afternoon push.
- After S4's run moves the clock, the lead changes: each later day the founder reads pushes at the run's real time of
  day plus one hour, until the push goes off. A run at 22:30 real time would push at about 23:30 every day.
- Apple reads the push's expiry (`apns-expiration`, the next 23:00 or the day's close on `dev`'s clock) as real time,
  so it is kept about 18 hours longer than meant: a phone that was off when it was sent can still receive it later, in
  the real night.
- Each move of `dev`'s clock past midnight starts a new budget day, so more than two pushes can land in one real day.
- A phone whose zone isn't the club's has its quiet hours in its own zone, as the spec says, still on `dev`'s clock.

None of this happens in the trial, which runs on `prod` with the real clock. On `dev` it is why the push goes off after
S4's report unless the founder chooses otherwise, and why S4's run is best made in the founder's daytime. If a push
comes at a bad hour meanwhile, the founder can turn Tadayo's notifications off in the iPhone's Settings.

## 5. Tests

`cd tools/ops && npx vitest run src/deploy-files.test.ts` (and the whole `unit` step): the `[env]` test fails on
`main`'s `fly.toml` with this test and passes with this change; the test of secrets fails if `fly.toml` sets any of the
APNs key's settings. The worker's own tests of the setting, the key and the list (`services/worker/src/start.test.ts`,
`push.test.ts`) and the Postgres tests of the limit (`tests/src/db/worker-push.test.ts`) are unchanged and run in `ci`.
No test starts the whole worker with `apns` (`tests/src/db/startup.test.ts` starts it with `none`), so the first whole
start with `apns`, and the start line of section 3, are on `dev`.
