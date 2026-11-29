# B2 PR 3, `ios/b2-home`: Home for an active or paused club

*28 November 2026, the ios lane. `docs/plans/ios-b2-calendar.md` section 4, PR 3, as design handoff 12 (`docs/design/handoff-12/check/handoff-12-check.md`) settles it. This file records only what the stage plan leaves open; everything else is there.*

## 1. What Home shows, from `getHome`

`RootModel` reads `getHome` for an active or paused club (`CalendarService.home(of:)`) and keeps one of these in `RootModel.Home`, replacing `.notInThisBuild` except where the stage plan keeps it:

| `getHome`'s mode | `RootModel.Home` | States |
|---|---|---|
| `waiting` | `.waiting(WaitingHome)`: the next occurrence, the newest of `recent_days` (the past day card), the server's clock, the club, `club_today`, and whether the list calls the club paused | `H01-waiting`, `H01-travelling`, `H01-travelling-dateline`, `H01-sunday`, `H01-after-close`; `H01-paused-own-day` when paused (FQ50) |
| `day`, an empty page | `.quiet(QuietHome)`: the open day, `next`, the clock, the club | `H01-quiet`; `H01-quiet-your-day` when `viewer.is_star` |
| `day`, a page with cards, or an empty page for a member who joined later (`viewer.joined_later`) | `.notInThisBuild` (FQ90's form, as built): an empty page may still hold drops added before the member joined, which aren't theirs (spec 07, T15), so "Nothing added for this day." could be untrue; B4's `H01-first-drop` and B5's `R01-joined-later` draw it | none new |
| `paused` | `.paused` | `H01-paused` |
| `no_days` | `.confirmDays(daysPerMember:)` when `getSchedule`'s proposal includes the caller with `my_state` `choosing`, else `.noDays` | `H01-confirm-days`, `H01-no-days` |
| `awaiting_activation`, `unavailable` | the list is read again (B1's one chain) | as B1 built |
| a not-found, and the club no longer listed | `.lost` | `H01-access-lost`, `F01-access-lost`, `M01-access-lost` |

## 2. Readings handoff 12 settles, and the ones this PR takes

- **One waiting card** (`handoff12.waitingCard`): every waiting Home, Sunday's and after-close's included, uses it, with no countdown-led form (2.1's `H01-sunday` is replaced) and no tiles (`handoff12.home.pastDayCard.shape`). The local opening date leads, then the local opening time and zone, then the club's date, time and zone when the zones differ, then the countdown. The plaque is the occurrence's own date. Days show in the countdown from 24 hours on ("1d 5h 59m", `handoff6.home.countdown.long`).
- **The past day card:** the newest of `recent_days` on a waiting Home, which lists only days the caller can still read something in (the contract's `recent_days`), last on the Home, a paused club's own day included, under its Club details (`handoff12.home.pastDayCard.scope`: "paused waiting if readable history exists"; frame 8's fixture has none, so `H01-paused-own-day`'s snapshot has none). None on a quiet day, on `H01-paused` (handoff 3's frame has none) or on no-days Home, whose `HomeNoDays` has no `recent_days` (handoff 12's check, section 5; the api lane adds an optional one, #164). Revisit does nothing until B5 builds the past day (FQ85).
- **Add and See captions** keep their target (`next`'s occurrence id, T4) and do nothing until B4 and PR 6 (FQ85). On the viewer's own day Add reads "Add to your {weekday}" (`handoff12.home.waiting.addOwn`).
- **The quiet day:** the day header as built (`DayHeader`), "Nothing added for this day.", "Earlier days are still in Memories.", Browse Memories (the Memories tab), and "Next: {name} · {date} at {time}" only when `next` is sent (`handoff12.home.quietOwn`). No add to the open day (T5). 2.1's Memories row needs a cover through the media route (B3), so it waits.
- **`H01-paused`:** handoff 3's words with handoff 5's body; View Memories opens the Memories tab; Club details opens Club details.
- **`H01-confirm-days`:** "The club’s days", handoff 6's line, Private drafts, and Choose your day (or days) pinned at the foot, which does nothing until `ios/b2-choose-days` builds G04 (FQ85). `H01-no-days` (handoff 12's frame 7): the same title and line with Private drafts and no button.
- **Lost access:** a not-found reads the list again; if the club is gone from it, Home shows `H01-access-lost` under the wordmark header, Friends and Memories take its form, and Choose a club opens the switcher: no other club is put in its place unannounced (handoff 6's `deniedHeader.selectedId`: "never substitute another club"). The lost club is remembered in memory until a club is chosen or the session ends, so a list read again meanwhile (Retry after the list failed, a club made or joined) shows it lost again while the list doesn't hold it. A relaunch keeps B1's rule, the first club when the kept one is no longer listed (`RootModelClubsTests.aKeptClubTheListNoLongerHoldsGivesWayToTheFirst`). With no club left, the no-club root. Club details' own not-found keeps B1's path (the list read again and its first club selected, `ClubDetailsUITests.testAClubNoLongerTheCallersClosesItsDetails`): this PR changes Home's chain only.

## 3. Time (T1, T5)

- Every countdown runs from `server_now` through `ServerClock` and the device's continuous clock, one refresh a minute (`Countdown.nextChange`); the wall clock is never read.
- After a waiting answer, Home is read again when the next `reveal_at` arrives by the server's clock; after a quiet day's, when its `close_at` does. The timer's own read runs outside its cancellation (a cancelled read fails on a phone: URLSession throws, and the client reads it as `.network`). The read keeps what shows until it answers, so nothing flashes. Returning to the app from the background reads Home again the same way; Control Center or a system sheet over the app doesn't. If a refresh fails (no answer, or a refusal), what shows stays while it's still true, a waiting Home until its opening and a quiet day until its close, and its own read stays set; one past its instant shows the failure with Retry, and nothing is asked again on its own. A read for a club left behind, or after Leave sign-in, is dropped (`epoch`, `homeReads`); a list read leaves any read of Home still out behind, and only the newest list read's answer counts (`listReads`).
- Not here: a paused club's note ("New days are paused.") follows the club list, as the switcher's Paused line does; Home's refresh reads Home only, so the note changes when the list is next read (a launch, Retry, a club chosen, made or joined). Reading the list again on returning to the app is B1's chain to change, not this PR's. A travelling member's quiet day reads its times in the club's zone with the zone spoken but not shown (`DayHeader`'s "Until 1 AM", "Next: … at 7 AM"): the open Home while travelling has no design yet (handoff 5's C-04, `H01-open-travelling`, B5).

## 4. Tests first, on Linux (`RootModelHomeTests`)

Each mode from a scripted `CalendarService`, whose reads fail from a cancelled task as the app's transport does; paused own day; a joined-later empty page; `no_days` with a proposal choosing, confirmed, and none; a schedule read that fails; a not-found with the club gone (lost), still listed (failed), and with no club left; the switcher's choice after a lost club; an answer after another club or Leave sign-in dropped; a lost club kept lost through a failed list read and Retry, and forgotten once a club is chosen; a Home answer from before a list read, and a list answer overtaken by a later read, dropped; the re-read's instant with a fake clock at a reveal and at a close, its read not cancelled; a refresh that keeps what shows until it answers, and, when it fails, while it's still true; a failed read at the opening that says so and asks no more; no date when none is sent (T49).

## 5. States snapshotted

`H01-waiting`, `H01-travelling`, `H01-travelling-dateline`, `H01-sunday`, `H01-after-close`, `H01-paused`, `H01-paused-own-day` and `-dark`, `H01-confirm-days`, `H01-no-days`, `H01-access-lost`, `F01-access-lost`, `M01-access-lost`, `H01-quiet`, `H01-quiet-your-day`, and a waiting card at the largest text and with a wait of a day or more.
