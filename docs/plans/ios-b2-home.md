# B2 PR 3, `ios/b2-home`: Home for an active or paused club

*28 November 2026, the ios lane. `docs/plans/ios-b2-calendar.md` section 4, PR 3, as design handoff 12 (`docs/design/handoff-12/check/handoff-12-check.md`) settles it. This file records only what the stage plan leaves open; everything else is there.*

## 1. What Home shows, from `getHome`

`RootModel` reads `getHome` for an active or paused club (`CalendarService.home(of:)`) and keeps one of these in `RootModel.Home`, replacing `.notInThisBuild` except where the stage plan keeps it:

| `getHome`'s mode | `RootModel.Home` | States |
|---|---|---|
| `waiting` | `.waiting(WaitingHome)`: the next occurrence, the newest of `recent_days` (the past day card), the server's clock, the club, `club_today`, and whether the list calls the club paused | `H01-waiting`, `H01-travelling`, `H01-travelling-dateline`, `H01-sunday`, `H01-after-close`; `H01-paused-own-day` when paused (FQ50) |
| `day`, an empty page | `.quiet(QuietHome)`: the open day, `next`, the clock, the club | `H01-quiet`; `H01-quiet-your-day` when `viewer.is_star` |
| `day`, a page with cards | `.notInThisBuild` (FQ90's form, as built) | none new |
| `paused` | `.paused` | `H01-paused` |
| `no_days` | `.confirmDays(daysPerMember:)` when `getSchedule`'s proposal includes the caller with `my_state` `choosing`, else `.noDays` | `H01-confirm-days`, `H01-no-days` |
| `awaiting_activation`, `unavailable` | the list is read again (B1's one chain) | as B1 built |
| a not-found, and the club no longer listed | `.lost` | `H01-access-lost`, `F01-access-lost`, `M01-access-lost` |

## 2. Readings handoff 12 settles, and the ones this PR takes

- **One waiting card** (`handoff12.waitingCard`): every waiting Home, Sunday's and after-close's included, uses it, with no countdown-led form (2.1's `H01-sunday` is replaced) and no tiles (`handoff12.home.pastDayCard.shape`). The local opening date leads, then the local opening time and zone, then the club's date, time and zone when the zones differ, then the countdown. The plaque is the occurrence's own date. Days show in the countdown from 24 hours on ("1d 5h 59m", `handoff6.home.countdown.long`).
- **The past day card:** the newest of `recent_days` on a waiting Home, which lists only days the caller can still read something in (the contract's `recent_days`). None on a quiet day, on `H01-paused` (handoff 3's frame has none) or on no-days Home, whose `HomeNoDays` has no `recent_days` (handoff 12's check, section 5; the api lane adds an optional one). Revisit does nothing until B5 builds the past day (FQ85).
- **Add and See captions** keep their target (`next`'s occurrence id, T4) and do nothing until B4 and PR 6 (FQ85). On the viewer's own day Add reads "Add to your {weekday}" (`handoff12.home.waiting.addOwn`).
- **The quiet day:** the day header as built (`DayHeader`), "Nothing added for this day.", "Earlier days are still in Memories.", Browse Memories (the Memories tab), and "Next: {name} · {date} at {time}" only when `next` is sent (`handoff12.home.quietOwn`). No add to the open day (T5). 2.1's Memories row needs a cover through the media route (B3), so it waits.
- **`H01-paused`:** handoff 3's words with handoff 5's body; View Memories opens the Memories tab; Club details opens Club details.
- **`H01-confirm-days`:** "The club’s days", handoff 6's line, Private drafts, and Choose your day (or days) pinned at the foot, which does nothing until `ios/b2-choose-days` builds G04 (FQ85). `H01-no-days` (handoff 12's frame 7): the same title and line with Private drafts and no button.
- **Lost access:** a not-found reads the list again; if the club is gone from it, Home shows `H01-access-lost` under the wordmark header, Friends and Memories take its form, and Choose a club opens the switcher: no other club is put in its place unannounced (handoff 6's `deniedHeader`). With no club left, the no-club root. Club details' own not-found keeps B1's path (the list read again and its first club selected, `ClubDetailsUITests.testAClubNoLongerTheCallersClosesItsDetails`): this PR changes Home's chain only.

## 3. Time (T1, T5)

- Every countdown runs from `server_now` through `ServerClock` and the device's continuous clock, one refresh a minute (`Countdown.nextChange`); the wall clock is never read.
- After a waiting answer, Home is read again when the next `reveal_at` arrives by the server's clock; after a quiet day's, when its `close_at` does. The read keeps what shows until it answers, so nothing flashes. Returning to the foreground reads Home again the same way. A read for a club left behind, or after Leave sign-in, is dropped (`epoch`, `homeReads`).

## 4. Tests first, on Linux (`RootModelHomeTests`)

Each mode from a scripted `CalendarService`; paused own day; `no_days` with a proposal choosing, confirmed, and none; a schedule read that fails; a not-found with the club gone (lost), still listed (failed), and with no club left; the switcher's choice after a lost club; an answer after another club or Leave sign-in dropped; the re-read's instant with a fake clock at a reveal and at a close; a refresh that keeps what shows until it answers; no date when none is sent (T49).

## 5. States snapshotted

`H01-waiting`, `H01-travelling`, `H01-travelling-dateline`, `H01-sunday`, `H01-after-close`, `H01-paused`, `H01-paused-own-day` and `-dark`, `H01-confirm-days`, `H01-no-days`, `H01-access-lost`, `F01-access-lost`, `M01-access-lost`, `H01-quiet`, `H01-quiet-your-day`, and a waiting card at the largest text and with a wait of a day or more.
