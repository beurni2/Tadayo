# B2 PR 7, `ios/b2-add-picker`: what + Add opens (C01)

*2 December 2026, the ios lane. `docs/plans/ios-b2-calendar.md` section 4, PR 7, as design handoff 12 settles it (`design/reference/claude-design/handoff-12/IMPLEMENTATION.md`, frames 17, 18 and 22; `design/reference/claude-design/handoff-12/screen-copy.json`, `C01-drafts-only`, `C01-picker-first-days` and `-xl`; `docs/design/handoff-12/check/handoff-12-check.md`), with handoff 6's X-15 (a member with no day). This file records only what the stage plan leaves open; everything else is there.*

## 1. What it builds, and where it opens

Today the header's + Add shows and does nothing (FQ85, ADR-029). This PR makes it open the picker, C01, in the system's sheet over whichever tab it was tapped on, from the selected club's header and from the no-club and denied headers alike (handoff 7's `noClubRootHeader.addRoute`, handoff 6's `deniedHeader.Add`). Cancel, at the bar's leading edge, or a swipe down closes it on that tab.

- **Always:** "Who is it for?", then Private draft and Open my drafts (frames 17 and 18). Both show and do nothing until B4 builds the private composer and Drafts (FQ85), as F02's actions do (the needs list's item 113).
- **With members to add to** (`C01-picker`, `C01-picker-first-days`, `-xl`): the club panel, the selected club's name over "Choose a club", which opens the club switcher over the picker (item 114); then the roster in the server's `position` order, Next up where its member is, never sorted by date (frame 18; spec 09, FQ26). A dated row chooses that member's `next_day`, by its occurrence's id (T4), and does nothing more until B4 builds the composer (FQ85). A member with no day is the name and photograph alone, never choosable, with nothing that says why (handoff 6's X-15; handoff 12's `rootTabs.Add.missingDate`; T15, T49).
- **With nothing to add to** (`C01-drafts-only`, frame 17): nothing more: "no blank person list, disabled club panel or invitation task". That is: no club; a club that hasn't started or is suspended; a club every tab shows lost or unavailable; and a roster in which nobody has a day (the first days before anyone confirms, `no_days`, a paused club once the viewer's own announced days have opened: FQ50).
- **While the roster loads, and after its read fails** (`C01-picker-loading`, `C01-picker-failed`, built from spec): the drafts as always, then Friends' loading words under the native indicator, or Friends' failure title and line with Retry pinned at the foot (item 115).

Nothing on it counts anyone, names who hasn't confirmed or says why a member has no date (T15, T33, T49).

## 2. What + Add offers, `AddDestinations` (`TadayoCore`)

`packages/swift/TadayoCore/Sources/TadayoCore/AddDestinations.swift`: from the selected club (nil with none, or while the tabs show it lost or unavailable) and the picker's own roster, one of `draftsOnly`, `loading`, `failed`, or `people(FriendsShown)`. Only an active or paused club's roster is read (`readsRoster(of:)`, as Friends reads it); a loaded roster offers its people only while one of them has a `next_day`. The rows are Friends' own (`FriendsShown`), so the order, the viewer's own row and Next up are decided once, and every target is the `next_day` the server sent, "the one an Add for them targets" (the contract's `Member`; spec 05): the picker works out no date and no weekday. A paused club's own announced day is offered until it opens, because the server sends it as the viewer's `next_day` until then (FQ50).

The picker reads its roster with its own `FriendsModel` (`RootModel.friends(deviceZone:)`), made as it opens (`TabsView.openAdd`) and again while it shows when the club it offers or that club's state changes (`TabsView.addKey`), and dropped when it closes. Its answers count only for the club and state it was made for, and a not found closes it and has the list read again (T9, T14), as Friends' does; Friends' own roster isn't touched.

## 3. The screen, `AddPicker` (`apps/ios/Tadayo/Tabs/AddPicker.swift`)

A `NavigationStack` with an inline bar titled "Add a drop" and Cancel at the leading edge (frames 17 and 18), over one scrolling column at every text size (`rootTabs.Add.AX5`, frame 22), 20 in:

- "Who is it for?" in `utilityTitle` 32/35 `primaryText`, the header trait, 20 under the bar (frame 18: 21);
- 32 under it Private draft (`PrivateDraftsEntry` with + Add's words, the folder and no chevron, at least 80 high: frame 18's `[20, 190, 353, 80]`), hinted "Start a private draft. Only you can see this.";
- 8 under that Open my drafts, a text action centred in a 46-high row (`[20, 278, 353, 46]`);
- with members, 32 under Open my drafts the club panel (`ClubPanel`, `packages/swift/TadayoDesign/Sources/TadayoDesign/Components/ClubPanel.swift`: `surface`, radius 12, at least 72 high, the name in `row` over "Choose a club" in `metadata`, 8 apart, 16 in, `chevron.down` in a 16-point box 16 from the trailing edge and 20 under the top), one button read as the club's name, hinted "Choose a club." (frame 18's control);
- 24 under the panel the rows (`PersonRow` with `purpose: .recipient`, Friends' row: 353 wide, at least 68 high dated and 52 undated, the text 49 in). At home a dated row's line is handoff 12's `friends.date`, "Tuesday, November 10 · Opens at 7 AM" (frame 18's words, the date in the phone's form as item 108 has it), read "Maya. Tuesday, November 10, 2026. Opens at 7 AM, New York." (`add.row.vo`, `.next.vo`), hinted "Choose this person and date." (`add.row.hint`); away it keeps Friends' travelling lines and reading, the phone's opening first (handoff 12: "local time comes first on Home, Friends, Add/F02/composer"; item 109).

The gaps the handoff names none of are the scale's step nearest frame 18's, listed in `AddGap`. The selected club's header hints + Add "Choose a person and day, or save a private draft." (handoff 12's words in every frame with that header: item 116); the no-club and denied headers keep "Save a private draft or open private drafts." (handoff 3's, which handoff 7 kept), since there + Add offers only the drafts.

## 4. Readings this PR takes (`docs/design/handoff-7/ios-lane-needs.md` section 26, items 114 to 117, for the next brief)

1. **The club panel's route** (item 114): frame 18's control routes to the "Authorized club picker"; built as the club switcher (`ClubSwitcher`) over the picker. Choosing a club there selects it everywhere, as the header's switcher does ("The selected club leads", book p13), and the picker then offers that club; Club details, Create a club or an invitation chosen there closes the picker and opens on the tab, as from the header.
2. **The picker loading and failed** (item 115): no frame. Built with Friends' words under the drafts, which stay usable: "Loading Friends…" under the native indicator, 32 under Open my drafts; "Couldn’t load Friends." with "Check your connection and try again." (or "Try again." for a refusal), and Retry pinned at the foot, hinted "Load Friends again.", the failure said to VoiceOver once as it shows. No club panel in either.
3. **The header's hint under a selected club** (item 116): handoff 12 gives + Add "Choose a person and day, or save a private draft." in every frame with a selected club, frames 11, 12 and 14 too, where + Add offers only the drafts (a club that hasn't started, the first days before anyone confirms). Built as delivered.
4. **Private draft's inset** (item 117): frames 17 and 18 draw its folder 13 in, level with the title, and the title from 71; built as Private drafts' row (`PrivateDraftsEntry`: the folder 16 in and centred, the title from 76.5), as Friends keeps it under handoff 12's frames 11 to 13.

## 5. Tests first, on Linux (`packages/swift/TadayoCore/Tests/TadayoCoreTests/AddDestinationsTests.swift`)

Which form + Add opens for no club, a club that hasn't started, a suspended one, an active or paused one with no roster yet, a roster loading or failed; frame 18's first days (the server's order, the targets by occurrence id, the undated members with none); everyone dated, the viewer's own day a target too (spec 08, addendum 4); nobody dated; a paused club with and without the viewer's own announced day (FQ50). Eight tests, written before `AddDestinations` existed; weakened rules (every club state read, a roster with nobody dated offered as people) fail three of them.

## 6. States snapshotted, and the UI test

- **`AddPickerSnapshotTests`** (`apps/ios/TadayoSnapshotTests/AddPickerSnapshotTests.swift`), the sheet's content from its top, as the switcher's are: `C01-picker` (light, dark, largest text with its end; 2.1's render, every member dated), `C01-picker-first-days` (light; frame 18) and its `-xl` (frame 22), `C01-drafts-only` (frame 17), and, built from spec, `C01-picker-loading` and `C01-picker-failed`. Then the readings (the heading, each button's hint, the order; each dated row one button read whole and hinted; an undated member the name alone; away, the phone's opening first; the drafts-only, loading and failed forms), where a row and the club panel lead (the row's own occurrence id, T4; an undated row nothing), Retry, and frame 18's gaps measured.
- **`TabsSnapshotTests`**: the selected header's + Add hint is now handoff 12's (item 116).
- **The UI test** (`FriendsUITests.testAddOffersTheDatedMembersAndCancelReturnsToTheTab`, on `-TadayoUITestFirstDays`): from Home, + Add opens the picker with Private draft, Open my drafts and the club; Nina's row, dated, is a button, and Ben's and Debby's, with no day, aren't; Cancel closes it on Home as it was.

## 7. Device checks for B2's TestFlight build (added to `docs/plans/ios-b2-calendar.md` section 5)

+ Add from each tab opens the picker over it and Cancel (or a swipe down) returns there; the club panel opens the switcher, and another club chosen there shows that club's members in the picker; with the phone in another zone the rows show your time first; VoiceOver reads each dated row whole, hinted "Choose this person and date.", and an undated row by name alone.
