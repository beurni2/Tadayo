import SwiftUI
import TadayoCore
import TadayoDesign

/// One member's next day, as a Friends row or Home's See captions opens it: the exact occurrence
/// the server sent (T4), the club it's in, and the server's time in the answer that named it,
/// which decides whether its date shows the year (`VisibleYear`; T1). Two are the same screen when
/// they name the same occurrence of the same club.
struct UpcomingDay: Hashable {
    let occurrence: Occurrence
    let club: ClubRef
    let serverNow: Date

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.club.id == rhs.club.id && lhs.occurrence.id == rhs.occurrence.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(club.id)
        hasher.combine(occurrence.id)
    }
}

/// Friends for an active or paused club (`F01-friends`, `F01-long-names`, `F01-friends-travelling`,
/// `F01-friends-first-days`, `F01-friends-unconfirmed`, `F01-paused`;
/// `docs/plans/ios-b2-friends.md` section 3), from one `listMembers` answer (`FriendsShown`):
/// - the page title, as `F01-no-club` has it, 32 under the header (`TabGap.pageTitle`);
/// - 8 under it "Choose who it’s for." in `body` `secondaryText` (handoff 6's
///   `friendsTitleToSubtitle`, `friends.subtitle`), or, for a paused club, "New days are paused."
///   in its place (handoff 12's frame 13);
/// - 24 under that Private drafts (`friendsSubtitleToDrafts`), shown and doing nothing until B3
///   and B4;
/// - 24 under it the roster (`PersonRow`), in the server's order and never by date, Next up where
///   its member is (handoff 12's `rootTabs.friends`; spec 09). A dated row opens the upcoming day
///   for that exact occurrence; a row with no date is the name and photograph alone, with nothing
///   to tap (handoff 6's `friendsRow.noOccurrence`).
///
/// Nothing on it counts anyone, names who hasn't confirmed or says why a member has no date (T15,
/// T33, T49). The zone and See schedule are pinned at the foot (`FriendsFooter`).
struct FriendsClub: View {
    let shown: FriendsShown
    let heading: AccessibilityFocusState<TabFocus?>.Binding
    let open: (UpcomingDay) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let labels = DateLabels(locale: locale)
        VStack(alignment: .leading, spacing: 0) {
            PageTitle(words: "friends.title")
                .accessibilityFocused(heading, equals: .heading)
            Text(shown.paused ? "friends.paused" : "friends.subtitle")
                .textRole(.body)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, FriendsGap.titleToSubtitle)
            PrivateDraftsEntry(
                title: Text("drafts.title"), subtitle: Text("drafts.subtitle"), action: {}
            )
            .padding(.top, FriendsGap.subtitleToDrafts)
            VStack(spacing: 0) {
                ForEach(shown.rows) { row in
                    PersonRow(
                        Self.member(row, in: shown), device: shown.deviceZone, labels: labels
                    ) {
                        guard let next = row.next else { return }
                        open(
                            UpcomingDay(
                                occurrence: next, club: shown.club, serverNow: shown.serverNow))
                    }
                }
            }
            .padding(.top, FriendsGap.draftsToRoster)
        }
    }

    /// A row as the roster component draws it, on Friends and in + Add's picker: the member's
    /// name, whether they're the viewer, the server's Next up and next day, and nothing else. No
    /// photograph is read yet: the avatar route is B3's, so every row shows its initial (FQ74).
    static func member(_ row: FriendsShown.Row, in shown: FriendsShown) -> PersonRow.Member {
        PersonRow.Member(
            name: row.person.displayName, photo: nil, isViewer: row.isViewer,
            isNextUp: row.nextUp,
            day: row.next.map {
                PersonRow.Day(
                    date: $0.localDate, opensAt: $0.revealAt, zone: shown.clubZone,
                    includingYear: row.includingYear)
            })
    }
}

/// `F01-not-started` (handoff 12's frame 12): Friends for a club that hasn't started. The page
/// title, "Friends will appear after the club starts." in `body` `secondaryText` 8 under it, and
/// Private drafts 24 under that; no roster, no footer and no read: Home keeps the setup review
/// (`rootTabs.friends.notStarted`).
struct FriendsNotStarted: View {
    let heading: AccessibilityFocusState<TabFocus?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageTitle(words: "friends.title")
                .accessibilityFocused(heading, equals: .heading)
            Text("friends.notStarted")
                .textRole(.body)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, FriendsGap.titleToSubtitle)
            PrivateDraftsEntry(
                title: Text("drafts.title"), subtitle: Text("drafts.subtitle"), action: {}
            )
            .padding(.top, FriendsGap.subtitleToDrafts)
        }
    }
}

/// Friends' footer, pinned above the tab bar for an active or paused club (handoff 12's
/// `rootTabs.friends.footer`, `friendsScheduleFooter`): the club's zone name ("New York") in
/// `metadata` `secondaryText` at the leading edge, and See schedule, a text action at the trailing
/// edge, hinted "Open the club’s week." (`friends.schedule.hint`), which pushes the club's week.
/// At the accessibility sizes the two stack and See schedule takes the width
/// (`friendsScheduleFooter.largeText`).
struct FriendsFooter: View {
    let zone: TimeZone
    let openSchedule: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.l))
        layout {
            Text(verbatim: DateLabels(locale: locale).zoneName(zone))
                .textRole(.metadata)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: openSchedule) {
                Text("friends.schedule")
            }
            .buttonStyle(
                TextActionStyle(placement: typeSize.isAccessibilitySize ? .leading : .trailing)
            )
            .accessibilityHint(Text("friends.schedule.hint"))
        }
        .padding(.horizontal, Spacing.inset)
        .padding(.top, Spacing.s)
        .padding(.bottom, Spacing.m)
        .background(Palette.canvas)
    }
}

/// Friends' gaps, `handoff6.spacing`'s where it names them, measured between line boxes.
enum FriendsGap {
    /// From the page title to its line: 8 (`friendsTitleToSubtitle`).
    static let titleToSubtitle = Spacing.s
    /// From the line to Private drafts: 24 (`friendsSubtitleToDrafts`).
    static let subtitleToDrafts = Spacing.xxl
    /// From Private drafts to the first row: 24, as handoff 12's frames 11 and 13 draw it (no
    /// spacing names it).
    static let draftsToRoster = Spacing.xxl
}
