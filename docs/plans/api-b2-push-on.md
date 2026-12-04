# The reveal push turned on for `dev`, for spike S4's run (`api/b2-push-on`)

Step 11 (x) (3) of the api lane's block (`docs/JOURNAL.md` section 1.2): spike S4's run on `dev` with the founder
(`docs/plans/api-b2-spike-push.md` section 3). The server's halves are merged (PR #120, device registration; PR #159,
the reveal push; PR #171, the accounts it may reach), and so is the ios lane's (PR #183, the app's registration, its
removal at logout and a tapped push's club), whose TestFlight build the ios lane uploads from `main`.

## 1. The change

- `fly.toml`: `TADAYO_PUSH = "apns"` (was `"none"`), its comment saying what `apns` reads. `dev`'s worker then sends
  the reveal push through Apple's APNs, with the Fly secrets `APNS_KEY_ID`, `APNS_KEY_P8` and `APPLE_TEAM_ID` (set by
  the founder on 2026-11-23), to the accounts the Fly secret `TADAYO_PUSH_ACCOUNTS` lists and to no other
  (`docs/plans/api-b2-push-accounts.md`).
- `tools/ops/src/deploy-files.test.ts`: the `[env]` test expects `apns`. It still holds `[env]` to its names, the image
  free of `TADAYO_PUSH` (the `Dockerfile`), and `fly.toml` free of any assignment to `TADAYO_PUSH_ACCOUNTS`.
- Nothing else: no code, route, table or migration; `prod` has no worker and no push (Gate D decides, `docs/LIMITATIONS.md`).

This is the one value the check newly allows (T58): a deploy of `dev` whose worker pushes. It is the founder's to
approve, on a card of its own, after the founder sets `TADAYO_PUSH_ACCOUNTS` on `tadayo-api-dev` (Fly, the app's
**Secrets** page; the value is the founder's own Supabase Auth user id from Supabase, `tadayo-dev`, Authentication,
Users, "User UID"; one to six ids separated by commas). The secret comes first: with `apns` and no list, the worker
stops at its start with `worker: TADAYO_PUSH_ACCOUNTS isn't set`.

## 2. What happens once it is merged

1. `deploy-dev` deploys `main` to `dev`'s API and worker, under a `dev` claim from the coordinator. Its log says
   whether the worker Machine runs (`deploy-branch`); a worker with no list stops at its start, which the deploy's
   smoke check reports as a crash, as on PR #118's merge (`docs/LIMITATIONS.md`, 2026-11-25). The worker's first
   line, in Fly's log of `tadayo-api-dev` and nowhere else, says it sends the reveal push "to the 1 account
   TADAYO_PUSH_ACCOUNTS lists" (the count only, never the ids).
2. From then on, whenever a day that a listed account reads opens on `dev`'s clock, the worker plans that account's
   reveal push and sends it to each phone it has registered, outside quiet hours (23:00 to 08:00 in the registration's
   zone), at most two a day (spec 21; T5, T36, T37). Every other account on `dev` is left out, counted, never named.
   `dev`'s clock leads real time, so a day can open at any real hour; the push then waits for the end of quiet hours.
3. Spike S4's run, `docs/plans/api-b2-spike-push.md` section 3 and `docs/plans/ios-b2-spike-push.md` section 5: the
   founder registers the phone in the build's Lab; the api lane moves `dev`'s clock (`ops` `dev-clock`, on the
   founder's yes) to a day's 07:00 in the founder's zone, where quiet hours hold the push to 08:00; the push arrives,
   previews off, and a tap opens that club and day. Then the report, `docs/spikes/S4-push.md`.
4. To turn it off again: a PR setting `TADAYO_PUSH = "none"`, or stopping the worker (`ops` `worker-scale --to
   stopped`), each on the founder's yes.

## 3. Tests

`cd tools/ops && npx vitest run src/deploy-files.test.ts` (and the whole `unit` step): the `[env]` test fails on
`main`'s `fly.toml` with this test and passes with this change; the worker's own tests of the setting, the key and the
list (`services/worker/src/start.test.ts`, `push.test.ts`) and the Postgres tests of the limit
(`tests/src/db/worker-push.test.ts`) are unchanged and run in `ci`.
