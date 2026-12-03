# Spike S4's ios half: asking for notifications, registering, the removal at logout, opening a push

Written 2026-12-03 for the B2 plan's row "S4, push" (`docs/plans/ios-b2-calendar.md` section 6), from
`docs/MILESTONES.md` (B0's spike table, "S4 Push"; "Spikes S1, S2 and S4, before Gate A"), the api lane's plan
`docs/plans/api-b2-spike-push.md` (section 0: the app's rules agreed with it; section 2.4: the payload), spec 21,
`docs/TECH-DESIGN.md` section 6 (device registration, (a) to (e)), the contract's `registerDevice` and `removeDevice`,
and T1, T5, T11, T14, T36, T37, T38, T50 and T52.

S4's goal (MILESTONES): a push with previews off reaches the founder's iPhone from the worker through APNs and opens the
exact club and day; a 7 AM reveal push is deferred to 8 AM by quiet hours, shown with the dev clock. The server's half
is on `main`: PR #120 (`api/b2-spike-devices`: the two routes), PR #159 (`api/b2-spike-push`: the worker's reveal push)
and PR #171 (only the accounts in `TADAYO_PUSH_ACCOUNTS` get one). `dev`'s worker sends nothing until a PR of the api
lane's sets `TADAYO_PUSH=apns` on the founder's own word, after the founder sets that list.

## 0. What this branch builds

One PR, `ios/b2-spike-push`, reviewed at full depth with a privacy and security reviewer (tokens, notifications), and
before it one CI-configuration PR (T58) that lets the app's release check accept the push entitlement (section 4).

1. **The removal secret and the registration** (`TadayoCore`, tested on Linux): a new secret at each sign-in, kept in
   the keychain on this device only; `registerDevice` once the account is complete and iOS has given a token; the
   removal at logout, sent until it ends; the rules agreed with the api lane (section 1).
2. **Opening a push** (`TadayoCore`'s `PushOpen` and `RootModel.open(_:)`): the payload's club, after rechecking
   access, or Home with nothing of that club (section 2).
3. **The app's part** (section 3): the push entitlement, the app delegate's token, the notification centre's delegate,
   `registerForRemoteNotifications` at each launch while notifications are allowed, and the Lab's **Push (S4)** page,
   the only place this build asks for notifications (T50; section 3.3).

Nothing else of spec 21 is built here: B8 builds the product's ask (`F02-first-receipt`, `S03-notifications`), the
preferences and every other event.

## 1. The removal secret and the registration (`TadayoCore`)

### 1.1 The pieces

- **`RemovalSecret`**: 32 random bytes from the system's generator (`SystemRandomNumberGenerator`, a cryptographically
  secure one on iOS and Linux), in base64url without padding: 43 characters, the contract's `RemovalSecret` (43 to
  128, `^[A-Za-z0-9_-]+$`). Its `description` and `debugDescription` hide it, so an interpolation never writes it
  anywhere (T52); only the request body reads `value`.
- **`DeviceService`**: `register(token:environment:timezone:secret:)` and `removeDevice(_:)`, as `TadayoAPI` makes
  them (`TadayoAPIClient+Devices.swift`), with `APIFailure`s: `registerDevice`'s 200 is a `DeviceRegistration` (its
  zone and `registered_at`, never the token), 400 `refused`, 401 `signedOut`, 403 `profileIncomplete`, 404 `notFound`,
  429 and 5xx `unavailable`; `removeDevice`'s 204 returns, 404 is `notFound`, 400 `refused`, 429 `unavailable`.
- **`DeviceKeyStore`**: where the secrets are kept, one item holding a `DeviceKeyring`: the current sign-in's secret,
  if any, with whether its registering has ended (a `NOT_FOUND`), and the secrets of earlier sign-ins whose removals
  haven't ended. The app's store is `KeychainDeviceKeys` (section 3.2); the tests use `InMemoryDeviceKeys`.
- **`DeviceRegistrar`** (`@MainActor`, `@Observable`): the rules below, driven by the root's events and iOS's, with
  the clock, the zone, the sleep and the secret's maker injected, so the tests use fake ones.

### 1.2 The rules (the api lane's section 0, and TECH-DESIGN section 6 (a) to (e))

- **A sign-in's secret.** A new secret at each sign-in (`signedIn`, after the verified code's session is kept), never
  one an earlier sign-in held ((a)). A launch that finds a session (`resumed`) keeps the secret kept for it, or makes
  one if none is kept (a sign-in from a build before this one). The secret is written to the keychain before anything
  sends it, and a sign-in whose secret couldn't be written registers nothing: a registration the app couldn't remove
  is never made ((c): "until then the app keeps what authorizes it").
- **Registering.** `registerDevice` goes once the account is complete (the root's tabs show: `accountReady`), iOS has
  given a token, the sign-in's registering hasn't ended, and no earlier sign-in's removal is still pending. It sends
  the token in hex, `production` (every build goes through TestFlight), the device's zone
  (`TimeZone.autoupdatingCurrent.identifier`, for quiet hours: T37) and the secret. It goes again when iOS gives
  another token, and when the app wakes in another zone; the same token and zone already registered in this launch go
  once. Each launch registers again, since iOS gives the token again at each launch (the server's budget day reads the
  newest `registered_at`: the api lane's 2.3). Once notifications aren't allowed (turned off in Settings), the token
  is let go (`tokenWithdrawn`) and nothing registers, not even for a new zone, until iOS gives one again; a
  registration already made stays until the sign-in ends (the Lab says so: `withdrawn`). At each return to the app the
  permission is read before the registrar wakes (`PushCenter.wake`), so a zone changed while notifications were turned
  off isn't registered first.
- **Its answers.** 200: registered. `NOT_FOUND`: registering has ended for this sign-in, written to the keychain, never
  retried, in this launch or the next ((e)); only a 404 with the contract's `NOT_FOUND` body counts, any other 404
  being a refusal; its secret is sent as a removal once, which ends on `NOT_FOUND`, or, if
  failed writes left an earlier account's secret current, ends that account's registration rather than keep its pushes
  coming to this phone. `signedOut`: nothing more for this sign-in (the root ends the session at
  its next read). `profileIncomplete`: waits for the account to be complete again. `refused`: nothing more in this
  launch. No answer, `unavailable` or `unreadable`: sent again after a delay that doubles from 5 seconds to at most 5
  minutes, and at the next wake.
- **The logout.** When the session ends (Leave sign-in, the Lab's Log out, or the server ending it), before the session
  is signed out: any `registerDevice` in flight is cancelled, and the current secret becomes a pending removal, written
  to the keychain. Until the session is signed out and the connections are made again (T11), nothing is sent, not by
  a return to the app nor by the retry timer. Then every pending removal is sent at once ((c): "the app sends the
  removal at the logout"), whatever its delay, and one still in flight over the old connections is cancelled and sent
  again over the new ones. An answer to a registration or a removal cancelled so, or to a registration of a secret no
  longer current, changes nothing here (each attempt carries its own number).
- **A launch with no session** (the session ended out of the app's sight: a refresh that found it ended, or the app
  stopped before the root ended the account) makes any kept current secret a pending removal, and sends it.
- **The pending removals.** Sent at once at each launch, logout and sign-in; at each wake once the delay after its last
  failure has passed; and after that delay while the app runs. A 204 or a `NOT_FOUND` ends a removal, and its secret is
  deleted ((d)). Anything else (no answer, a 429, a 5xx, a 400, an unreadable answer) keeps it, and its delay doubles
  from 5 seconds to at most 5 minutes ((c)). The delay is held in memory: a new launch sends at once.
- **One sign-in after another.** A new sign-in sends no `registerDevice` until every earlier sign-in's pending removal
  has ended, and sends those at once, without waiting out their delay (the api lane's section 0: the server can't tell
  which of two sign-ins on one phone came first). While one can't end, the new sign-in gets no pushes and the app keeps
  sending it.
- **The keychain.** Nothing is written until the keyring has been read, so a read refused for a moment (before the
  first unlock) never writes an empty keyring over pending secrets; each event tries the read again. What a refused
  write leaves in memory is written again at the next event. A logout or a launch with no session while the keyring
  can't be read is remembered in memory, so the secret it finds once it can is made a pending removal, not used. A
  kept keyring that doesn't decode whole (a shape a later build wrote, a damaged field) keeps every secret still in
  the contract's shape, each once (`DeviceKeyring(salvaging:)`), so no pending removal is lost with the rest; a
  current secret whose ended flag can't be read becomes a pending removal, since nobody knows its state; one with no
  secret is deleted. A secret kept twice is removed once, both copies with it.

### 1.3 Tests first (`DeviceRegistrarTests`, `RemovalSecretTests`)

Each with a fake service whose answers the test holds, a fake clock and sleep, and an in-memory keyring:

- a sign-in makes a secret, keeps it, and registers once the account is complete and a token has come, with
  `production`, the zone and that secret; nothing is sent before both; the same token and zone go once in a launch;
  another token, or a wake in another zone, registers again;
- a relaunch with the session keeps its secret; one with no secret kept makes one;
- `NOT_FOUND` ends registering, kept across a relaunch, never retried, and sends the secret's removal once;
- `signedOut`, `profileIncomplete` and `refused` stop as section 1.2 says; a failure is sent again after its delay,
  not before;
- the logout cancels a registration in flight, keeps the secret as a pending removal before the session is signed out
  and sends it after; between the two a wake sends nothing; once signed out every pending removal goes at once,
  whatever its delay, and one in flight is sent again; a 204 or a `NOT_FOUND` deletes the secret; a failure keeps it and sends it again after a delay
  that doubles to 5 minutes, at a wake past the delay and not before one, and at once at a launch;
- a launch with no session makes a kept secret a pending removal and sends it;
- a new sign-in sends the earlier removals at once and registers only after every one has ended; while one fails,
  nothing registers;
- a registration's answer that lands after the logout changes nothing for the next sign-in;
- a keyring that can't be read writes nothing; one that can't be written registers nothing and is written at the next
  event; one that doesn't decode whole keeps its secrets still in shape;
- a token withdrawn registers nothing, not even in a new zone, until iOS gives one again;
- a cancelled removal's late answer leaves the one sent again in flight, so a sign-in doesn't send it a third time;
  a secret kept twice is removed once;
- the secret: 43 base64url characters from 32 bytes, another each time, its value hidden from `description`.

The suite has a time limit of a minute, and `idle()` waits by looking again each millisecond, stopping when its task
is cancelled, so a registrar that never lets a test's wait end fails at the limit rather than hangs; the fake's held
calls give up after 20 seconds, and the tests' waits for a call after 5, each with an issue.

## 2. Opening a push

### 2.1 The payload (the api lane's 2.4, agreed on 2026-11-24)

`{"aps": {"alert": {"body": "Debby’s day is ready"}, "sound": "default", "thread-id": "<club id>"},
"tadayo": {"open": "day", "club_id": "<club id>", "occurrence_id": "<occurrence id>"}}`

`PushOpen(userInfo:)` reads only `tadayo`: `open` is a closed set, of which this build knows `day`; with `day`, both
ids must be strings of the contract's `Id` shape (1 to 64 of `[A-Za-z0-9_-]`). Anything else (an unknown `open`, a
missing or misshapen id, no `tadayo`) is `.home`: the app opens as it is. The alert's text is never read. No badge, no
`content-available`, no notification extension.

### 2.2 `RootModel.open(_:)` (T38, T14)

- **The tabs show the account's clubs:** a club the list holds becomes the selected one (a choice, as the switcher's
  is, so a club Home had found lost gives way to it) and Home is read for it, which rechecks access: a club the server
  no longer shows the caller reads the list again and shows H01-access-lost, as any Home does. A club the list doesn't
  hold changes nothing: Home stays as it is, with nothing of that club.
- **The account is still being read** (a launch from the push, the account's read failed and waits for Retry, or the
  list loading or failed): the push is held in memory until the list's next answer, which selects its club if it holds
  it, before the club kept for the account.
- **Anything else** (sign-in, the age or profile step, a Leave under way): nothing is opened, and a held push is let go
  when the session ends, sign-in shows or the account reads as incomplete: a push that reaches the phone after a
  logout opens nothing (T38; FQ151). The record of what a push opened (`pushOpened`, and the Lab's last push in
  `PushCenter`) is forgotten when the account is left, a held push's included, and again when a new sign-in begins
  (`RootModel`'s `began`), so a push tapped in between isn't shown to the next account (T11).
- **The day.** A day is open on Home from 07:00 to 01:00 (T5), and the push says it is ready, so the club's Home is that
  day; its page is B5's (`docs/plans/ios-b2-home.md` section 1, FQ90's words until then), and so is the day's own read
  (`getOccurrence`) that a push after the close would open in Memories. Until then the root records, for the Lab, what
  the Home read for the pushed club found: that day open, another day open, or no day open (`pushOpened`). Nothing of
  the day is read but what Home already reads.

### 2.3 Tests first (`PushOpenTests`, `RootModelPushTests`)

- the agreed payload opens its club and day; an unknown `open`, a missing, empty, non-string or misshapen id and no
  `tadayo` are `.home`; extra keys are ignored; the alert alone is `.home`;
- with the tabs on another club, the push selects its club and reads its Home; on its own club, Home is read again; a
  club not in the list changes nothing; a held push selects its club when the list answers, before the kept club; one
  opened on the account's failure line waits for Retry; a list with no club, a logout or an incomplete account lets it
  go; sign-in ignores it; a club Home found lost gives way to the push's; the record is forgotten at a logout and at
  a new sign-in;
- the record: that day, another day, no day open;
- the registrar's events come from the root in order: `noSession` or `resumed` at launch, `signedIn` after the session
  is kept, `accountReady` when the tabs show, `signingOut` before the session is signed out and `signedOut` after
  `left`.

## 3. The app

### 3.1 Notifications and the token

- `apps/ios/project.yml`: the app's entitlements gain `aps-environment: production` (the Tadayo target alone; the share
  extension gets no push). An archive is signed ad hoc and keeps it; the export signs for App Store Connect with a
  profile that holds the Push Notifications capability. The B0 steps turned that capability on for `app.tadayo`
  (`docs/plans/B0.md`, Apple's row); if it isn't on, automatic signing turns it on at the export, so the upload card asks
  the founder first, as #96's did for the associated domain (`CLAUDE.md`, "Ask me first").
- `TadayoAppDelegate`: `didFinishLaunchingWithOptions` makes `PushCenter` the notification centre's delegate (so a
  launch from a push is handed over) and, when notifications are allowed (`authorized`, `provisional` or `ephemeral`),
  calls `registerForRemoteNotifications`; `didRegisterForRemoteNotificationsWithDeviceToken` hands the token, as hex,
  to the registrar; `didFailToRegisterForRemoteNotificationsWithError` records that iOS gave none, for the Lab. A build
  where notifications aren't allowed registers nothing: an alert it couldn't show would still spend the budget. Turning
  them off in Settings afterwards lets the token go at the next return to the app, so nothing registers again, but
  leaves the registration until the logout (B8's `S03-notifications` decides more).
- `PushCenter` (`@MainActor`, app target): the delegate. `willPresent` shows a push that arrives while the app is open
  as a banner with its sound, in the list, never a badge, and records its arrival for the Lab; `didReceive` reads
  `PushOpen` from the payload and hands it to `RootModel.open(_:)` from a task of its own, so iOS isn't kept waiting
  while Home is read, holding it until the graph is made. At each return to the foreground, and at each wake for the
  uploads once the graph is made, the permission is read again, then the registrar wakes (pending removals past their
  delay, a zone change: `PushCenter.wake`).

### 3.2 The keychain (`KeychainDeviceKeys`)

One generic password, service `app.tadayo.devices`, the environment as its account, in the access group
`group.app.tadayo`, readable after the first unlock, on this device only, never synchronised, as the session's item
(`KeychainSessionStore`). It holds the secrets and the ended flag, as JSON, nothing else. An earlier install's item is
not forgotten at a reinstall (FQ87 forgets the session and the links): its pending removals and its current secret,
with no session kept, are sent as removals at the first launch, which ends that sign-in at the server ((c)). The share
extension never reads it.

### 3.3 The Lab's **Push (S4)** page

The only place this build asks (T50: "when explaining day-ready alerts"): a line that explains it ("Tadayo tells you
when a day is ready, never between 11 PM and 8 AM.", the api lane's quiet hours: a 7 AM reveal's push is due at 8 AM in
the device's zone, `docs/plans/api-b2-spike-push.md` section 2.2) above **Ask for notifications**, which asks for alerts
and sounds, never badges, and registers. Then plain lines, like the rest of the Lab: whether notifications are allowed;
the registration (none, waiting for the account, the token, or an earlier removal; registered at the server's time in
its zone; ended; refused; failing and retrying); how many removals are pending; and the last push, with when it was
delivered, when it arrived in the open app or was opened, whether its club was in the list and selected, and whether
Home showed that day. **Copy log** copies those lines: no id, no name, no token, no secret, no push text (T52).

## 4. The release check (CI configuration, its own PR first: T58)

`tools/ci/ios_release_steps.py`'s `entitlement_problems` lets the app, and only the app, hold `aps-environment`, and
only as `production`, in the archive's check and the export's, as #96 did for the associated domain. It is allowed,
not required, so `main` stays releasable before the app declares it. After this PR merges, a follow-up CI PR
(`ios/b2-push-entitlement-required`) requires it, as #102 did for the associated domain.
`tools/ci/ios_release_steps_test.py`: the app's `production` passes, signed and archived; `development`, a list and the
share extension holding it fail; the project test checks that `project.yml` declares it, if at all, on the Tadayo
target alone and as `production`.

## 5. The founder's steps (after the PR's merge, a TestFlight build, and the api lane's push-on PR)

1. In the build, Lab, Spikes, **Push (S4)**: tap **Ask for notifications** and allow them; the page then says
   registered. Settings, Notifications, Tadayo, Show Previews: Never, for the "previews off" half.
2. The founder sets `TADAYO_PUSH_ACCOUNTS` (their own account) and approves the api lane's PR that turns
   `TADAYO_PUSH=apns` on for `dev`; the api lane moves the dev clock to a day's 07:00 in the founder's zone (held to
   08:00 by quiet hours), and the push arrives. Tap it: Tadayo opens on that club's Home. In the Lab's page, **Copy
   log**, and send it.
3. Log out in the Lab, then ask the api lane to check that the sign-in's registration is gone.

## 6. Risks

- **The capability at Apple.** If `app.tadayo` lacks Push Notifications and the API key can't turn it on, the export
  fails with a profile that lacks `aps-environment`; the founder then turns it on in Certificates, Identifiers &
  Profiles.
- **The simulator** never gets a token, so the registrar is tested through `TadayoCore` (`DeviceRegistrarTests`,
  `RootModelPushTests`), the calls through `TadayoAPI` (`DeviceCallsTests`), and the app's keychain item, token and Lab
  lines through the `ios` workflow's unit tests (`KeychainDeviceKeysTests`, `LabPushSpikeTests`, `AppLaunchTests`). The
  Lab's spike pages are workbenches with no snapshot, as S1's and S6's have none; only the device run shows a push
  arriving.
- **A removal while the phone is offline for days** leaves the old sign-in's pushes reaching the phone until it lands,
  which the contract accepts (TECH-DESIGN section 6: "Until it lands, the old account's pushes can still reach the
  device"). The logout's removal runs with no background-task assertion, so an app suspended before its answer sends
  it at the next launch, return or upload wake (`docs/LIMITATIONS.md`).
- **One phone, two environments.** Each environment keeps its own secrets (the keychain item's account), so a `prod`
  build installed over a `dev` one of the same bundle never sends `dev`'s removals: `dev` keeps that sign-in's
  registration, with the same token, until a `dev` build runs again or the token moves to a later `dev` sign-in. The
  step is to log out in the `dev` build before installing the other (`docs/LIMITATIONS.md`); the trial's install steps
  carry it.
