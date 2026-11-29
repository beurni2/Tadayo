# Tadayo handoff 12

Stage B2 · The club’s days · 28 November 2026

This handoff contains the 22 requested phone frames, in the brief’s exact order, and the decisions needed to implement them. Each SVG is 393 × 852 points; each PNG is 786 × 1704 pixels. The SVGs contain vector text outlines; Arimo’s regular, bold and variable fonts and licence are included. Native iOS controls are reference drawings: the implementation uses the system navigation, tab bar, menus, alerts and accessibility behavior.

Brand revision 1.1 and handoff 7’s whole component sheet are unchanged. This handoff changes scheduling states and specific copy/component contracts. It does not introduce another brand revision or add a feature.

## 1. Authority and reading order

The founder’s supplied handoff 12, the current repository’s founder decisions FQ125–127 and FQ130–131, and the server’s dated responses supersede the old whole-week membership-change flow. Only the newcomer chooses a free day. Members already in the schedule reconfirm nothing. The current fetched clubs schema also declares RemovedCandidate: handoff 11’s older note that removal had no command is historical, not a new backend task for this handoff.

Read this guide, then component-contracts.json → handoff12 and copy-contracts.json → handoff12. The cumulative H1–H11 objects remain byte-for-value unchanged for provenance. For B2, resolve the explicit copy-replacements.json inventory and retired-state-map.json before old maps. Unaffected later B1 contracts still govern sign-in, invitations and approvals; common-word aliases in the repaired copy list change text ownership only, never those routes or permissions.

The repository’s Kitchen table contract example is not the fixture for this handoff. Use the brief: Ben Monday, Maya Tuesday, Alex Wednesday, Sam Thursday, Debby Friday; Leila joins in frame 5. Frame 6 uses only Ben, Debby, Maya and Alex, as the brief’s separate three-to-four-member example.

## 2. Frame index

| Order | Exact title | State |
|---|---|---|
| 01 | G04-confirmed | Ben’s successful first-day receipt and read-only week |
| 02 | G04-own-confirmed | Ben reopens the confirmed picker; nothing is editable |
| 03 | G04-day-taken | Alex took Wednesday; Monday stays selected |
| 04 | G04-confirm-failed | Monday confirmation got no answer; choice stays |
| 05 | G04-change | Leila chooses the only free weekday, Saturday |
| 06 | G04-change-freed | Alex chooses from Thursday, Friday and Saturday |
| 07 | H01-no-days | Active club with no open/next day and no own choice |
| 08 | H01-paused-own-day | Ben’s announced Monday leads despite the pause |
| 09 | H01-quiet-your-day | Ben’s open Monday with no drops |
| 10 | H01-travelling-dateline | Nina’s Saturday opens on Sunday in Auckland |
| 11 | F01-friends-unconfirmed | Names/photos only before any first-day confirmation |
| 12 | F01-not-started | Friends before club activation; Private drafts retained |
| 13 | F01-paused | Ben-only Kitchen table; no fabricated next date |
| 14 | M01-not-started | Memories before activation |
| 15 | M01-first-days | No history and no guessed Next line |
| 16 | M01-paused | Kitchen table’s readable dated archive |
| 17 | C01-drafts-only | Private draft and Open my drafts, no member target |
| 18 | C01-picker-first-days | Stable roster; dated targets and inert undated rows |
| 19 | G04-change-dark | Frame 5, dark |
| 20 | G04-change-xl | Frame 5, accessibility 5 |
| 21 | H01-paused-own-day-dark | Frame 8, dark |
| 22 | C01-picker-first-days-xl | Frame 18, accessibility 5 |

The two AX5 proofs deliberately show legal scrolled viewports. The entire heading, context, rows and preceding actions remain in the same document; nothing is deleted to fit the proof. Content height, offset, target bounds and full copy are recorded in the manifest. First arrival begins at the top. Frame 20 shows Friday and the selected Saturday above the growing Confirm button; frame 22 shows Ben’s inert row and Maya’s dated choice. Both retain native navigation.

## 3. Choosing and confirming days

### Successful confirmation and reopening

Frame 1’s receipt is Your day is confirmed. Its supporting line is Your Monday starts on 9 November 2026. This replaces Confirmed days will go ahead when there is no contest to explain. The server returns that first date. The observation is Thursday 5 November 2026 at 9:41 AM New York; Maya, Alex, Sam and Nina confirmed Wednesday 4 November at 9 AM. Monday 9 November at 7 AM is at least 24 elapsed hours after Ben’s confirmation. Debby’s unconfirmed Friday has no name and says No reveal scheduled. Sunday remains Revisit / No reveal scheduled.

Back and Done return to the originating screen. They never expose the editable picker again. The route to frame 2 is Friends → See schedule → Ben’s own Monday, or Club details → Schedule → Ben’s own Monday. The viewer’s own confirmed weekday is the only applicable disclosure in that read-only week; other members’ rows stay static. Frame 2 shows Monday checked with Confirmed and the line Your Monday stays the same each week. There is no Choose action on Home once Ben is confirmed, and no facility to move a confirmed weekday.

### A day was just taken

Frame 3 places the exact failure after the instructions, before the weekday list: Couldn’t choose Wednesday. Wednesday is now Alex’s day. Your other choices are unchanged.

Keep Ben’s last saved choice, Monday. Replace Wednesday’s stale presentation with Alex / Confirmed / check, read-only and spoken as Taken. Other proposed days retain their empty circles and the shared Proposed tag. The line is announced once, politely. It clears on Ben’s next successful choice or authoritative confirmation, or when leaving the picker; it does not disappear on an arbitrary timer. A failed replacement choice replaces this line with that action’s actual failure.

### Confirmation got no answer

Frame 4’s line is Couldn’t confirm Monday. Check your connection and try again. The refusal variant is Couldn’t confirm Monday. Try again. The line uses the same placement and an 8-point gap to the first row. VoiceOver reads exactly the visible line once and keeps focus on Confirm Monday. The inline text remains available in reading order but is not a second live announcement.

Keep the choices and proposal revision. Retry replays the same confirmation request, payload and idempotency key; a lost answer may hide a successful server commit. Show no receipt or optimistic confirmed date until the authoritative result is reconciled. While the command is pending, use Confirming… and a native spinner, disable repeat submission and conflicting choice writes, and announce Confirming your Monday once. Keep the accessibility identifier stable; its busy label is Confirming Monday, with a Busy value. If the viewer wants another choice after an uncertain result, reconcile the outstanding command first; a genuinely new choice uses a new command/key. A revision/state conflict uses the relevant refreshed authoritative picker or receipt rather than an endless generic retry.

### A new member chooses a free day

Frame 5 keeps the existing picker anatomy, not the old membership comparison. Leila has joined Kitchen table on Monday 16 November 2026 at 9:41 AM New York. Monday to Friday are taken and name Ben, Maya, Alex, Sam and Debby. Leila chooses Saturday. The only start explanation is Starts in the week after you confirm. There is no date, inferred week start, countdown or proposed calendar date before confirmation.

After confirmation, use frame 1’s receipt anatomy with Your day is confirmed. and Your Saturday starts on 28 November 2026. That exact date comes from the server. It is not Saturday 21 November. Existing members see Leila’s confirmed Saturday in the read-only club week immediately and are asked nothing. The local confirmation path uses the server’s FQ130 rule; the app never computes the first date itself.

Frame 6 follows the separate three-to-four-member example. Ben keeps Monday, Debby Tuesday and Maya Wednesday. Alex selects Thursday; Friday and Saturday remain Available. These freed weekdays are not a comparison proposal for Ben, Debby or Maya. No existing member gets a confirmation action.

### What existing members see after a day is freed

Keep the quiet built direction: no banner, count, cause, actor or new task. Standing weekly assignments update immediately. Home, Friends and Add show the next actual server-supplied eligible occurrence; they must not simply derive next week from the reduced standing week.

The cancellation boundary matters: existing announced second weekdays from the next Monday onward are cancelled; days already announced in the current week still open. After the Monday 16 November join, Ben’s already-announced Thursday 19 November can therefore remain an eligible collecting day, Debby’s Friday 20 and Maya’s Saturday 21 can remain, while the corresponding dates from Monday 23 November onward are cancelled. The UI follows each actual response and need not announce this transition. Cancelled content remains hidden under the existing access rules. Nobody’s second day is automatically restored after a later leave.

### Retired screens

Retire G04-change-member, G04-transition-week, G04-change-confirmed-review, G05-schedule-review and G05-schedule-review-confirmed. They represent an existing-member reconfirmation that no longer happens. Do not alias them to a comparison or a saved-confirmation banner. Existing members continue the ordinary read-only schedule. New members use G04-change while choosing, then the ordinary receipt and own-confirmed picker. The full route retirement map is included.

## 4. Contests, names and spoken time

Keep empty selection circles on every choosable proposed day. No redraw of the five older picker frames or the adopted brand sheet is required to remove them: their omission was a rendering defect, and the written behavior stands.

A member choosing the contested day sees Friday is contested. and Choose another day to confirm, or keep your choice. For several contested weekdays, use the localized plural template. No second meaning of proposed appears above Proposed for you. Confirmation is unavailable while any required chosen day is contested. Its hint is Friday is contested. Choose another day to confirm. There is no yet and no promise that the conflict will end.

A member outside the clash gets the ordinary Choose a day that works for you, then confirm. and You can change your choice before confirming. The row still says Contested / No reveal scheduled, without choosers’ names or a count. Its hint explains the voluntary exposure: Choose Friday to see the names of the people choosing it. Your name will be visible to those people. Once the viewer joins the clash, FQ46 permits the names. Truthful rows may allow someone to infer absences; do not add labels, reminders or counts that identify who has not confirmed.

Mark the viewer inside the person item before formatting a list. The display list is Ben · You and Debby, not Ben and Debby · You. Use localized ListFormatter after replacing Ben with Ben · You. Spoken items use Ben, you before joining, so the marker clearly belongs to Ben. Never add a viewer suffix to the whole string.

Read the picker’s club/zone and hours as one group: Sunday people. New York. 7 AM to 1 AM the next morning. Do not also expose both child labels so New York is spoken twice. Keep visible club-and-zone metadata above hours. When travelling, local time comes first on Home, Friends, Add/F02/composer and each local-times sheet block, followed by club time. Same IANA zone gets one block; different zones still get named blocks even if today’s offsets happen to match.

The switcher has pluralized 1 person and {memberCount} people from the authorized joined roster. Active with an open day: 6 people · Debby’s Friday. Active with a next day: 5 people · Next: Maya. Active without an open/next day: 6 people, with no fabricated person/date. Not started, Paused and Unavailable stay neutral state labels; no approval/acceptance counts. An inaccessible club gets no roster-derived count or date. Native selection announces Selected once through its trait.

## 5. Home: a date before a countdown

Frame 7 adopts The club’s days and Your club’s next scheduled day will appear here. There is no Choose your day when the server says the viewer has no choice. Keep Private drafts. Do not call the club paused, blame another member, invent an opening or expose a generation error through product copy.

Frame 8 keeps Ben’s own announced Monday 23 November ahead of a pause empty state. Use the normal waiting card, Add to your Monday and See captions. Below those normal actions, the quiet metadata line New days are paused. and Club details explain the wider state without displacing the occasion. After this day closes, show Ben’s next announced own day if one exists; only after none remains does H01-paused replace it. A collecting own occurrence is addable; an already-open day remains frozen. The proof’s observation time is Monday 16 November 2026 at 9:41 AM New York, yielding 6d 21h 19m. This is a declared screenshot observation instant, not a new scheduled occurrence.

Frame 9 adopts the built own-day header: MONDAY 9 NOVEMBER, Your Monday, Until 1 AM · Kept in Memories. Under it: Nothing added for this day., Earlier days are still in Memories., Browse Memories and Next: Maya · Tuesday 10 November at 7 AM. Do not add a late top-level upload action. Header Add can still reach an authorized future collecting day or a private draft. Conversations on accessible revealed drops retain their separate rules; this quiet day has none to display.

Frame 10 uses one waiting-card hierarchy across the date line. The main date is Sunday 8 November, then Opens at 1 AM · Auckland, then Saturday 7 November · 7 AM · New York. Nina’s occasion remains Nina’s Saturday and the plaque remains SAT 07, the club date. The countdown is 5h 59m, below the date/time information. It never replaces the date as the only strong text. The instant is Saturday 7 November 2026 at 1:01 AM New York, or 7:01 PM Auckland. Open is 2026-11-07T12:00:00Z; now is 2026-11-07T06:01:00Z.

### Waiting-card geometry and type

| Part | Size and role | Placement/behavior |
|---|---|---|
| Card | 353 wide; 216 minimum high; radius 18 | 20-point inner inset; grows for a second zone line and Dynamic Type |
| Plaque | 45 × 55 | 20 from top/leading; occurrence’s club date |
| Person photograph | 48 × 48 | 20 from top/trailing; circular, original pixels, 1-point separator edge |
| Next up | 13/18 bold, footnote | Above the occasion |
| Occasion | 31/34 bold, largeTitle | Above the card |
| Main opening date | 17/22 bold, body | 96 below card top, always present |
| Opening and other-zone lines | 13/18 regular, footnote | 124 below card top; second zone adds 26 points |
| Countdown | 25/29 bold, title2 | 170 below card top; moves down with added zone lines |
| until opening | 13/18 regular, footnote | Beside countdown at default size; stack when needed |
| Plaque weekday/day | 10/12 bold caption2; 25/28 bold title2 | Existing plaque roles |

Card text uses onAccent. Its canvas-filled plaque uses primaryText, not onAccent; fallback avatar uses avatarCanvas/onAvatarCanvas. There is no photo tint or theme filter. The card is one VoiceOver group with its occasion and exact opening target, including year, local zone first. Do not expose another countdown target or announce every timer tick. Twenty-four hours or more includes days.

### The past-day card

Keep one outlined H01-after-close card on waiting Home, not photo tiles. Choose the most recent closed day in which this viewer can still read at least one surviving item. If the latest day is empty or inaccessible, consider the next-most-recent eligible day without exposing the excluded one. A zero-readable-item day produces no card. Do not choose by the club’s latest timestamp alone.

This applies to waiting, after-close, Sunday, no-days and paused waiting Home when readable history exists. It is not an extra section on an open feed, a quiet open day, a pre-activation Home or a denied tab. Frame 10’s eligible day is Debby’s Friday 6 November. Frame 8 supplies no past-day record, so it does not fabricate one.

## 6. Friends, Memories and Add

Frame 11 retains the stable Sunday people order and name/photo-only rows before anyone confirms. There are no dates, arrows, disabled buttons, reasons or hints on those rows. Private drafts is first; New York and See schedule keep their pinned leading/trailing footer. See schedule can still lead to the viewer’s own picker. Header Add offers private drafts only until a real collecting occurrence exists.

Frame 12 says Friends will appear after the club starts. Keep the selected Sunday people header and the standard Private drafts row. Show no fabricated active roster or schedule footer before activation. Home continues to own setup review. Frame 13 says New days are paused. and shows Ben’s actual active member row; departed people are not current targets. If the server still supplies Ben’s own announced collecting day, its real date and normal route appear instead of the name-only row. A missing date gets no invented explanation.

Frame 14 says Memories will appear after the club starts and a day opens. Frame 15 uses Your first memories are ahead. with no Next line. Frame 16 keeps readable Kitchen table history, filters, search and Favourites during the pause. The date/identity covers use the supplied people and November week. No authorized Kitchen table photographs were supplied, so the proof does not relabel Sunday people’s chair, dog or other media as Kitchen table’s history. Production uses eligible unfiltered thumbnails when supplied; the date cover is the neutral no-thumbnail presentation. The proof assumes these existing authorized archive records, as requested; it creates no live history.

Frame 17 has only Private draft and Open my drafts. There is no blank person list, disabled club panel or invitation task in Add. It serves a not-started club, first days before confirmation, paused club without an announced collecting own day, or H01-no-days without eligible collecting targets. An eligible open occurrence alone does not make a top-level destination: it is already frozen.

Frame 18 keeps the same roster order as Friends: Ben · You, Maya, Alex, Sam, Debby, Nina. Nina is Next up, without being moved to the top. Eligible dates are Nina Saturday 7, Maya Tuesday 10, Alex Wednesday 11 and Sam Thursday 12 November 2026, opening at 7 AM New York. Ben and Debby have name/photo only and no interaction. The list is not sorted by date. Private draft and Open my drafts precede it. A tap chooses the exact collecting occurrence; the existing final Add confirmation remains a separate commit.

Rows grow with content. Photos keep their separator edge; Next up stays 13/18 bold; disclosures are 20 points at default and native-scaled at accessibility sizes. The entire row is the target, not the arrow alone. No occurrence means no row button. The two AX5 frames retain every word and route in a single scroll document.

## 7. Handoff 6 check: each of the 13 items

| Item | Decision |
|---|---|
| 1 · Selection circle | Keep the empty circle on every choosable proposed/available day. Its absence in older renders was a defect. |
| 2 · Friends details | Keep zone-leading/See schedule-trailing footer, all photo edges, bold Next up, 20-point default chevrons and filled native selected tab. |
| 3 · Kept dates | Old membership comparisons retire. In any valid read-only kept-date context, retain year, middle-dot join, wrapping and AX vertical stacking. |
| 4 · Spacing | Follow the written H6 spacing values, not loose render measurements. Text/list geometry grows intrinsically. |
| 5 · Denial screens | Keep emptyTitle 25/30 title2, title 32 below root header and leading Get help. Neutral identity only; no cached club data. |
| 6 · Waiting card | Keep the book’s geometry/photo/type above. Explicit change: the local opening date always leads, including a different local date. |
| 7 · Refused confirmation | Announce once, politely; focus stays on Confirm. Do not read the whole screen or announce nested text twice. |
| 8 · Switcher count | Joined authorized roster uses 1 person / people. Open, next and no-day variants have explicit templates. |
| 9 · Suspended details | Keep Club details entry for a still-listed selected club; open neutral Club unavailable. No cached details or Leave from there. |
| 10 · Long documents | Title/context/help scroll. Pin native bars, Confirm, Friends footer and tabs only. No font shrinking or clipped rows. |
| 11 · Receipt navigation | Back/Done return to origin. Reopening the viewer’s own weekday gives the read-only confirmed picker. |
| 12 · Copy files | Full repaired replacement inventory and fixture-only registry included. Invalid combined hours/zone and name·Confirmed mappings are retired. |
| 13 · Native targets | Switcher and row controls do not overlap. Authorized paused Invite someone remains centred. Native sheets/menus/tabs own their runtime behavior. |

The machine-readable h6-check-resolution.json repeats these decisions. The original first-days picker’s Proposed tag and circle remain distinct: one describes a proposal, the other is the selector. A selected circle on cover2 in dark now has a 2-point onCover2 outer stroke, action fill and onAction check; do not rely on the two pale fills to distinguish it.

### Replacement scopes

All seven formerly unscoped entries are whole replacements of their H5 entries, bounded as follows. Their current H12 refinements are explicit in component-contracts.json.

| Rule | Current scope |
|---|---|
| choiceRules | G04 choices and contest behavior only; no roster consent/access-policy changes |
| firstDays | Independent first-day confirmation; newcomer starts use FQ130, not a revived whole-week flow |
| waitingHero | Authorized waiting Home; H12 date-leading geometry replaces the conditional date omission; no open-header changes |
| localTimesSheet | Open-first occurrence list, native sheet, local-first blocks and year/VoiceOver rules |
| travellingRows | Dated Home/Friends/F02/composer/Add and time-sheet formatting; no eligibility computation |
| switcherStatus | Authorized club-list states and joined-people counts; inaccessible rows expose no metadata |
| selfName.occasions | Title/sentence case and viewer marking inside a person item before list formatting |

The old changeRows comparison is additionally retired. The valid large-text principles survive on the new picker: no columns, no shrinking, growing confirmation footer and a scrolling document. No fields that revive all-member confirmation survive through an inheritance chain.

## 8. Copy inventory, dates and local-times fixture

copy-replacements.json contains the complete named H5/H6 takeover list, the omitted same-copy aliases, explicit split targets and H12 replacements/retirements. Every target resolves. The two old entries that pointed at unused combined forms are not replacement entries: handoff3.G05.schedule.revealHoursZone and handoff3.G04.conflict.assigned are recorded as retired. Render club/zone then hours as separate visible children; name then Confirmed as separate row children. Do not replace those two entries with another unused combined string.

Never instantiate calendar.assigned, calendar.hoursZone, calendar.peopleZone, calendar.context.zoneOnly, details.footer.zoneOmitted or friendsRow.allRowVoiceOverLabels. copy-examples.json marks fixture-expanded names, clubs, zones, dates and explicit examples as non-production. The per-frame expanded English text in screen-copy.json is also example data, not an application string catalogue. Supply actual club/person/timezone/date parameters from the authorized server response. The one key for Your days are confirmed. remains handoff5.calendar.confirmed.title.many.

The year rule is now mechanical. Include year in every spoken full date, every date in either local-times sheet, confirmation starts, calendar boundaries and any kept dates. A visible live Home/Friends/Add date may omit it only when it is in the server-derived current year of the displayed timezone. Include it for a different year, a local/club year crossing or a self-contained unanchored date. A visible Memories month-and-year heading establishes year for its tiles until the next heading; outside it, each exact archive date includes its year. VoiceOver always includes year. This replaces the undefined phrase no clear year context. Never consult an untrusted device wall clock to create schedule truth.

For any valid read-only kept-date string, use full date with year, join dates with a middle dot at default size and wrap naturally; at accessibility sizes, one date per line. These formatting rules do not restore the retired change comparison.

G05-local-times’ open-day fixture is exactly 2026-11-06T14:41:00Z: Friday 6 November 2026, 9:41 AM New York and 2:41 PM London. Debby’s open Friday is first; it opened at 12:00Z and closes at 06:00Z on Saturday 7 November, or 7 AM Friday to 1 AM Saturday New York, 12 PM Friday to 6 AM Saturday London. Then Nina 7 November, Ben 9, Maya 10, Alex 11 and Sam 12. In every block, Your time · London precedes Club time · New York. Keep FQ83: no second future Debby block in this sheet; F02/composer show that next target when it is selected. H6’s no-open same-zone fixture is 2026-11-07T06:01:00Z, Nina first. Both use server instants and actual IANA formatting, not permanent offsets.

## 9. Invitation removal follow-ups

The proposer’s own proposed row remains a route to the invitation page even though proposing saved the proposer’s approval. It gets a disclosure chevron followed by a separate More control. The included components/proposer-invitation-row.svg draws both without adding a 23rd phone frame. The row’s main target ends at x329; More begins there and is at least 44 wide. They never overlap.

The main row’s spoken name is Leila. Proposed by Ben. Proposed. with the hint Open Leila’s invitation. It opens G05-members-invite for Leila. More is More options for Leila’s invitation and opens only authorized management actions. At AX sizes the row grows; the controls remain separate. Other members never receive this owner-only removal control, and no joined member gets it.

The invitation page’s More also includes Remove invitation for the inviter while the candidate has not joined. Keep the existing link-state restrictions: Accepted/Needs to accept again cannot Create new link or Revoke link, but can still Remove invitation until joining when the server authorizes it. Revocation alone still retains the roster place; removal ends it.

Replace the success acknowledgement with Leila’s invitation has ended. Use the same factual state statement for every authoritative removed answer, including one where something else ended it a moment before. It does not attribute the action to this tap or expose another actor. It is private feedback to the initiating viewer, not a club announcement. Do not claim success on a missing response. Names substitute through handoff12.removal.ended.

From Members, keep the candidate’s identity, proposer and Proposed tag while the command is pending. Add Removing… and a native spinner in the growing candidate row, make its disclosure and More temporarily unavailable, and announce Removing Leila’s invitation. once. Other read-only rows remain. The full ownership/permission rule still comes from the server.

On a no-answer failure, keep the last verified rows and show Couldn’t confirm that Leila’s invitation to Kitchen table was removed. Check your connection and try again. On refusal, show Couldn’t remove Leila’s invitation to Kitchen table. Try again. Use the same inline error form after the proposed list and before the footer, not a toast. Re-enable the row controls after the failure resolves. Focus stays near the initiating More; announce the line once. Reconcile/replay the same uncertain command instead of inventing a fresh destructive operation.

On an authoritative ended result, drop the candidate row, refresh the roster, and stay on Members. Move VoiceOver focus to the next surviving row at that position, otherwise the preceding row, otherwise the Members heading. In the Leila-at-end fixture, it goes to Debby’s row. Announce Leila’s invitation has ended. once. Do not return focus to a vanished More control.

Others retain the existing neutral routes: an unused removed/unknown link gives G02-revoked; an account that accepted sees G03-declined; remaining invitees review G02-changed; other members get Review the updated roster. No message identifies the remover, a reason or an answer. The current server contract distinguishes only the accepted account’s authorized preview, not public token lookups. Invitation tokens stay in URL fragments, never server logs or analytics; these designs do not change that boundary.

## 10. Welcome at accessibility 5

Follow the system’s UIFontMetrics scaling for each role. The brand line remains dayTitle, relative to largeTitle; the explanation remains body. Do not force the frame’s 1.28 ratio at accessibility categories. Approximately 54-point brand copy leading an approximately 48-point explanation by 1.12 is acceptable. Preserve weight, order and spacing, let both wrap and scroll, and keep all routes reachable. Handoff 9’s frame 20 is not a font cap or a reason to multiply the brand line again.

## 11. Implementation verification

The pack validates frame names/order, 393 × 852 SVGs, 2× PNGs, outlined portable vectors, fonts, unchanged brand tokens, cumulative-contract preservation, named-copy resolution, target bounds and date-fixture arithmetic. It also renders the PDF and screens for visual inspection. It does not certify a live iOS build, VoiceOver focus, API replay, eligibility, localization or OS-specific bar rendering.

In the app, verify a lost successful confirmation replay, a genuinely taken weekday, every proposed-day circle, the new-member first date, the current-week second-day exception, anonymous unconfirmed rows, Add eligibility at reveal cutoff, local-first cross-year dates, no duplicate spoken errors, separate row/More focus and native AX reflow. These checks concern the behaviors changed here; they do not require redesigning unrelated B1 screens.

## 12. Consulted sources

Repository: https://github.com/beurni2/Tadayo, main, retrieved 28 November 2026. source-provenance.json records each returned Git blob, not an asserted common commit. The attached founder brief is retained verbatim as SOURCE_BRIEF.txt.

Consulted the design book 2.1, build spec v3, new direction addendum r1, INVARIANTS, QUESTIONS, reference INVENTORY, adopted brand README, handoff 11 cumulative contracts, handoff 6 contracts and its check/findings, the current clubs schema, and the new-member-day and invitation-removal plans. Existing H6 frames and the book’s own phone renders supplied the visual references; revision 1.1 assets and H7’s sheet were reused unchanged.
