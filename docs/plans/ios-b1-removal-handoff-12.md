# ios/b1-removal-handoff-12: handoff 12's answers on removing an invitation

Stage B1's follow-up to #158 (`ios/b1-remove-invitation`, `docs/plans/ios-b1-remove-invitation.md`), from `main`
after `ios/b2-home-no-days-past` (#167). Design handoff 12 answered the needs list's items 81 to 85
(`docs/design/handoff-7/ios-lane-needs.md`); its check (`docs/design/handoff-12/check/handoff-12-check.md`, sections 4
and 6) says what changes in what #158 built, and that it changes in this PR.

## 1. The sources

- Handoff 12: `design/reference/claude-design/handoff-12/IMPLEMENTATION.md` section 9,
  `component-contracts.json` (`handoff12.H11Followups`), `copy-contracts.json` (`handoff12.removal.*`),
  `copy-replacements.json` (the success line's replacement) and `components/proposer-invitation-row.svg` (the
  proposer's own row, drawn without a phone frame).
- The check's section 4 (the four changes) and section 6 (the states whose snapshots move).
- Spec 04 and 32, A01; T7, T14, T15, T19, T33, T41 to T43, T45, T47, T52; FQ148, FQ149; the needs list's items 81
  to 85.

## 2. What changes

### The ended line (item 83; `handoff12.removal.ended`)

Every removed answer the server gives says "{name}’s invitation has ended." once, on the setup list, in Members and
from the person's invitation page, in place of handoff 11's "{name}’s invitation was removed.": it names nobody's
action, so it holds when something else ended the invitation a moment before. Only the words change
(`remove.success` in `Localizable.xcstrings`); when it's said stays as #158 built it. Never on a missing answer.

### The proposer's own row in Members (item 81; `handoff12.removal.members.open`, `.more`)

The row keeps its chevron and its route to the person's invitation page (#146), and its own More follows it: the
row's target runs from the margin to x329 and More's 44-point target from x329 to the trailing margin, x373, the full
height of the row, never overlapping (`H11Followups.proposerRow`). The chevron stays where #146 put it (its 20-point
box at x297, 12 before the row's target ends). VoiceOver reads the row "Leila. Proposed by Ben. Proposed." with the
hint "Open Leila’s invitation." (FQ149's other reading, which handoff 12 gives) and More "More options for Leila’s
invitation". The row with no route (a club whose invitation page doesn't open, `openInvitation` nil) keeps handoff
11's frame 5: More 12 after the words, 4 past the margin. The snapshots of an active club's Members as the proposer
(`G05-members-with-proposed-remove`, `-removing`, `-remove-failed`) now pass the route, as the app does there.

### The person's invitation page (item 82; `handoff12.removal.invitationPage.remove`)

- **More options** (`G05-members-invite` and its states) ends in Remove invitation, destructive with `trash`, read
  "Remove invitation for Nina", on every state while the person hasn't joined: the page's row is the setup list's
  row for one person (`InvitationRow`), whose menu always ends in it, so `removable:` goes. The other items are the
  setup list's too: Revoke link becomes the ordinary item with `link` (handoff 11's section 1) and the menu is headed
  "{name}’s invitation". A revoked page, whose only link item is the primary's Create new link, now has More options
  with Remove invitation alone.
- **The confirmation** is the setup list's alert, "Remove {name}’s invitation?", its body `withOthers` when the open
  revision lists anyone else (`InvitationList.othersInvited(besides:)`), else `last`.
- **While it's out** (built from spec, as Revoke link's form on the page): the card says "Removing…" in the status's
  place with no glyph, every control waits, and "Removing {name}’s invitation." is said once, politely, only once the
  model starts it.
- **On the server's answer** the page has ended (`InvitationListModel.ended`, set on the answer for a page, whatever
  the read after it says) and says the ended line (`notice`), and every link kept for the person goes
  (`dropCandidate`). The tabs close the page, as they do when the person joins, and what's under it (Members, or
  Club details after Invite someone) reads again; the tabs say the ended line once (`TabsView`), as the page comes
  off. Since the review: after every answer but a session ended, the page tells Club details
  (`InvitationListModel.answered`, `ClubDetailsModel.pageAnswered`), as Members' own removal settles itself: the
  person's kept name step and page go once they've gone (the answer, or a read after it that no longer lists them),
  Members' line for anyone goes (another removal ran), a removed answer drops the row at once (focus as for Members'
  own removal), Members, once read, is read again (in place of a read asked before the answer, so that read can't
  bring the row back), and the details are read again, so Invite someone comes back once the place is free, wherever
  the page was left; the tabs read nothing more when a removal's answer ended the page (it said so: its `notice`).
  While the page's removal is out, even after Back, Members shows the row's busy form, every route waits, Invite
  someone isn't offered and no other person's page opens (`ClubDetailsModel.removalOut`), so the page whose answer is
  awaited stays the one told; and the page's Remove invitation waits for Club details' own removal, name step or
  decision (`ClubDetailsModel.pageHeld`, the page's `held`): one change in flight per club, both ways.
- **A failure** keeps the page with its line above the controls, said once, in #158's words (no answer or an
  unreadable one: "Couldn’t confirm that…"; a refusal: "Couldn’t remove…"; a not found while the person is still
  listed: "This invitation is no longer available."); a not found whose read no longer lists them ends the page with
  nothing said, as a join does.

### Members' removal forms and focus (item 85; `H11Followups.membersBusy`, `.membersFailed`, `.membersFocus`)

- **The failure line** sits after the proposed list and before the footer (24 after the last proposed row, the footer
  32 under the line), wherever the failed row stands, not under that row (#158's placement).
- **Focus after a removal**: the row now in the removed one's place, else the one before, which is the last member's
  row when no proposed row is left, else the Members heading (`Roster.RemovalFocus.heading`, the club's title). Members
  always lists the viewer, so the heading is a fallback for a roster with no row at all, which #158 left with nowhere.
- **The busy form**, as built: "Removing…" with the system's indicator in the growing row, the row's route (chevron)
  and every More unavailable, "Removing {name}’s invitation." said once. Since the review the waiting route keeps its
  words' tokens (`.unchangedWhenPressed` in place of `.plain`, whose waiting form dimmed the whole row below
  contrast): `membersBusy` keeps the name, the proposer and the tag, and book p26 uses no global opacity.

## 3. Tests first, on Linux

`swift test --package-path packages/swift/TadayoCore`.

- `InvitationListModelTests`: `aPagesRowNeverOffersRemoval` goes.
- `InvitationRemovalTests`: `thePageOffersTheRemovalForTheCallersOwnPersonInEveryState` (`canRemove` and the row's menu
  on the page, in place of a page's row never removed, now `anotherMembersCandidateIsNeverRemoved`);
  `onTheAnswerThePageEndsAndSaysSoBeforeTheReadAfterIt` (ended and the notice on the answer, the kept link dropped,
  before the read after it answers, whether that read answers or fails); `aPagesFailureKeepsThePageWithItsLine`;
  `aPagesNotFoundEndsItWithNoEndedLineOnceTheReadNoLongerListsThePerson`.
- `MembersRemovalTests`: `focusGoesToTheRowInItsPlaceElseTheOneBeforeElseTheHeading`.
- `InviteLaterTests`: the page's menu now ends in Remove invitation.

Hosted (`TadayoSnapshotTests`, iOS 27.2): the ended line's words; the proposer's row a button with the hint and More
after it, each a separate element; the failure line after the last proposed row and before the footer when the failed
row isn't last; the page's More options holding Remove invitation on every state, and its "Removing…" card read as
the status; a layout test of the proposer's row (`ApproveSnapshotTests`): the row's target ends where More's begins,
44 before the trailing margin, and with no route, handoff 11's frame 5. A UI test
(`InviteLaterUITests.testBenRemovesNinasInvitationFromNinasPage`): from the page, More options, Remove invitation,
the alert, and the page closing onto Club details, read again.

## 4. The states to snapshot

Moved, each with `-dark` and `-xl` where it has them: `G05-members-with-proposed-own`,
`G05-members-with-proposed-remove`, `G05-members-removing`, `G05-members-remove-failed`, and the page's states whose
More options appear or change: `G05-members-invite-revoked` (More options now shown) and any whose drawing moves.
New: `G05-members-invite-removing` (built from spec). `G01-invite-people-removed` keeps its picture: the ended line is
said, not drawn. Each moved image is read at full size beside its frame and taken in only as read.

## 5. Not in this PR

- A device check of VoiceOver after a removal (the ended line once the page comes off, focus on Members): it goes
  into the next TestFlight build's steps, which listen for "{name}’s invitation has ended." as the page closes, since
  the pop's screen change could cut a polite announcement short.
- Anything for the other audiences (G02-revoked, G03-declined, G02-changed): unchanged, as handoff 12 says.
- The chevron's and More's height against handoff 12's specimen, and the proposer's row and its page at the largest
  text, where single words break inside themselves: kept as built and asked (the needs list's items 89 and 90).
