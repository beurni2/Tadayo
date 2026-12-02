import SwiftUI
import TadayoCore
import TadayoDesign

extension EnvironmentValues {
    /// The phone's zone, which decides whether a day's opening is read there as well as in the
    /// club's zone (T2): the system's, and a fixed one in snapshots.
    @Entry var deviceZone = TimeZone.autoupdatingCurrent
}

extension ClubRef {
    /// The club's zone, an IANA identifier the server checked when the club was made (spec 05).
    /// Foundation reads every one; GMT stands only for one it couldn't, which never comes.
    var zone: TimeZone { TimeZone(identifier: timezone) ?? .gmt }
}

/// A waiting Home (`H01-waiting`, `H01-sunday`, `H01-after-close`, `H01-travelling`,
/// `H01-travelling-dateline`, and a paused club's own day, `H01-paused-own-day`): "Next up" in
/// `nextUp` 13/18 `secondaryText`, 32 under the header (`homeContentTopAfterHeader`); 8 under it
/// the waiting card with its title (`WaitingCard`); then, 16 under the card
/// (`waitingCardToPrimary`), "Add for Nina", or "Add to your Monday" on the viewer's own day
/// (`handoff12.home.waiting.addOwn`), and See captions 8 under it (`primaryToCaptions`). Under
/// them, on a paused club's own day, "New days are paused." in `metadata` `secondaryText` 24 down
/// (`sectionGap`) and Club details 8 under it (`H01-paused-own-day`; FQ50); then, 24 down
/// (`captionsToPast`), the most recent past day the viewer can read something in
/// (`PastDayCard`), when the server sends one, last on every waiting Home, a paused club's
/// included (`handoff12.home.pastDayCard.scope`; frame 8's fixture has none).
///
/// See captions pushes the upcoming day's header for its exact occurrence (`UpcomingDayScreen`;
/// `docs/plans/ios-b2-friends.md` section 1); Add and Revisit show and do nothing yet: Add's
/// composer is B4's and the past day B5's (FQ85). Each names its exact occurrence in its hint (T4).
///
/// The countdown runs from the server's time when Home answered and the time that has really
/// passed since (`ServerClock`), and changes once a minute (`Countdown.nextChange`); the
/// phone's own clock decides nothing (T1). When the day opens, the model reads Home again.
struct HomeWaiting: View {
    let home: RootModel.WaitingHome
    let heading: AccessibilityFocusState<TabFocus?>.Binding
    let openDetails: () -> Void
    var seeCaptions: () -> Void = {}
    @Environment(\.deviceZone) private var device
    @Environment(\.locale) private var locale
    /// The server's time as of the last minute the countdown changed, by the clock it was read
    /// from: an answer that brings another clock reads its own at once.
    @State private var tick: Tick?

    private struct Tick {
        let clock: ServerClock
        let now: Date
    }

    var body: some View {
        let labels = DateLabels(locale: locale)
        let serverNow =
            (tick?.clock == home.serverClock ? tick?.now : nil)
            ?? home.serverClock.now(at: .now)
        VStack(alignment: .leading, spacing: 0) {
            Text("home.nextUp")
                .textRole(.nextUp)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxxl)
            WaitingCard(
                occasion(serverNow), isViewer: home.isOwnDay, photo: nil,
                remaining: Countdown(target: home.next.revealAt).remaining(at: serverNow),
                device: device, labels: labels
            )
            .accessibilityFocused(heading, equals: .heading)
            .padding(.top, Spacing.s)
            Button {
            } label: {
                Text(verbatim: addWords(labels))
            }
            .buttonStyle(.tadayoPrimary)
            .accessibilityHint(Text(verbatim: addHint(labels)))
            .padding(.top, Spacing.l)
            Button(action: seeCaptions) {
                Text("home.captions")
            }
            .buttonStyle(.tadayoText)
            .accessibilityHint(
                Text(
                    verbatim: String(
                        format: String(localized: "home.captions.hint"),
                        occasionInSentence(labels)))
            )
            .padding(.top, Spacing.s)
            if home.paused {
                Text("home.paused.note")
                    .textRole(.metadata)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.xxl)
                ClubDetailsAction(club: home.club.name, action: openDetails)
                    .padding(.top, Spacing.s)
            }
            if let past = home.pastDay {
                PastDayCard(
                    star: past.star.displayName,
                    isViewer: past.star.membershipID == home.club.myMembershipID,
                    date: past.localDate,
                    includingYear: VisibleYear.needed(
                        for: past.localDate, serverNow: serverNow, clubZone: home.club.zone,
                        device: device),
                    labels: labels, revisit: {}
                )
                .padding(.top, Spacing.xxl)
            }
        }
        .task(id: home.serverClock) { await runCountdown() }
    }

    /// Once a minute, as the countdown's minutes change, until the day opens.
    private func runCountdown() async {
        let countdown = Countdown(target: home.next.revealAt)
        while !Task.isCancelled {
            let current = home.serverClock.now(at: .now)
            tick = Tick(clock: home.serverClock, now: current)
            guard let change = countdown.nextChange(after: current) else { return }
            try? await Task.sleep(for: .seconds(change.timeIntervalSince(current)))
        }
    }

    private func occasion(_ serverNow: Date) -> Occasion {
        let next = home.next
        let zone = home.club.zone
        return Occasion(
            star: next.star.displayName, date: next.localDate, opensAt: next.revealAt, zone: zone,
            includingYear: VisibleYear.needed(
                for: next.localDate, opensAt: next.revealAt, serverNow: serverNow,
                clubZone: zone, device: device))
    }

    private var local: LocalOpening? {
        LocalOpening(
            opensAt: home.next.revealAt, clubDate: home.next.localDate,
            clubZone: home.club.zone, device: device)
    }

    private func weekday(_ labels: DateLabels) -> String {
        labels.weekday(home.next.localDate)
    }

    /// "Nina’s Saturday", or "your Monday" (handoff 6's `occasionInSentence`).
    private func occasionInSentence(_ labels: DateLabels) -> String {
        home.isOwnDay
            ? String(format: String(localized: "home.occasion.self.inSentence"), weekday(labels))
            : labels.personDay(name: home.next.star.displayName, date: home.next.localDate)
    }

    private func addWords(_ labels: DateLabels) -> String {
        home.isOwnDay
            ? String(format: String(localized: "home.addOwn"), weekday(labels))
            : String(format: String(localized: "home.addFor"), home.next.star.displayName)
    }

    /// The exact occurrence Add will target, its opening in full with the year, the phone's zone
    /// first when it isn't the club's (`handoff12.home.waiting.addOwn.hint` and
    /// `.travelling.hint`; `handoff6.home.addFor.hint` and `.travelling.hint`).
    private func addHint(_ labels: DateLabels) -> String {
        let zone = home.club.zone
        let club = labels.fullDateTime(home.next.revealAt, in: zone)
        let clubZone = labels.zoneName(zone)
        let own = home.isOwnDay
        let subject = own ? weekday(labels) : occasionInSentence(labels)
        guard let local else {
            return String(
                format: String(localized: own ? "home.addOwn.hint" : "home.addFor.hint"), subject,
                club, clubZone)
        }
        return String(
            format: String(
                localized: own ? "home.addOwn.travelling.hint" : "home.addFor.travelling.hint"),
            subject, labels.fullDateTime(home.next.revealAt, in: local.zone),
            labels.zoneName(local.zone), club, clubZone)
    }
}

/// Club details as a leading text action, labelled with its words and hinted "Open details for
/// Kitchen table." (`handoff6.paused.details.vo`, `.hint`), on a paused club's Home.
struct ClubDetailsAction: View {
    let club: String
    var underPrimary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("home.details")
        }
        .buttonStyle(TextActionStyle(placement: underPrimary ? .underPrimary : .leading))
        .accessibilityHint(
            Text(verbatim: String(format: String(localized: "home.details.hint"), club)))
    }
}

/// An open day with nothing added (`H01-quiet`, and `H01-quiet-your-day` for the viewer's own):
/// the open day's header as built (`DayHeader`), 32 under the header; "Nothing added for this
/// day." in `emptyTitle` 25/30 `primaryText`, 64 and 4 under it (the frame's 68, as a sum of
/// book p35's steps); "Earlier days are still in Memories." in `body` `secondaryText`, 24 under it
/// (`homeTitleToBody`, where handoff 12's frame draws 16); Browse Memories, the secondary button,
/// 24 under that, which opens the Memories tab; and, when the server sends the club's next day,
/// "Next: Maya · Tuesday 10 November at 7 AM" in `metadata` `secondaryText`, 32 under it
/// (`handoff12.home.quietOwn`); on a paused club's own day, "New days are paused." in `metadata`
/// `secondaryText` 24 down (`sectionGap`) and Club details 8 under it, last, as on the waiting
/// own day (handoff 12's `home.pausedOwn`: "New days are paused in metadata below normal
/// actions, then Club details"; built from the contract, with no frame). Nothing adds to the open
/// day: its cutoff was 7 AM (T5).
///
/// The header's 44-point photo of the star that handoff 12's frame draws isn't built, as
/// `DayHeader` says. The next day reads in the club's zone; a travelling member's quiet day is
/// B5's, with the travelling header (`H01-open-travelling`).
struct HomeQuiet: View {
    let home: RootModel.QuietHome
    let heading: AccessibilityFocusState<TabFocus?>.Binding
    let browseMemories: () -> Void
    let openDetails: () -> Void
    @Environment(\.deviceZone) private var device
    @Environment(\.locale) private var locale

    var body: some View {
        let labels = DateLabels(locale: locale)
        let serverNow = home.serverClock.now(at: .now)
        let zone = home.club.zone
        let day = home.day.occurrence
        VStack(alignment: .leading, spacing: 0) {
            DayHeader(
                open: DayHeader.OpenDay(
                    star: day.star.displayName, isViewer: home.day.isStar, date: day.localDate,
                    closesAt: day.closeAt, zone: zone,
                    includingYear: VisibleYear.needed(
                        for: day.localDate, serverNow: serverNow, clubZone: zone,
                        device: device)),
                labels: labels
            )
            .accessibilityFocused(heading, equals: .heading)
            .padding(.top, Spacing.xxxl)
            Text("home.quiet.empty")
                .textRole(.emptyTitle)
                .foregroundStyle(Palette.primaryText)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxxl + Spacing.xxxl + Spacing.xs)
            Text("home.quiet.body")
                .textRole(.body)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxl)
            Button(action: browseMemories) {
                Text("home.quiet.memories")
            }
            .buttonStyle(.tadayoSecondary)
            .padding(.top, Spacing.xxl)
            if let next = home.next {
                Text(verbatim: nextLine(next, labels: labels, serverNow: serverNow))
                    .textRole(.metadata)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(Text(verbatim: nextSpoken(next, labels: labels)))
                    .padding(.top, Spacing.xxxl)
            }
            if home.paused {
                Text("home.paused.note")
                    .textRole(.metadata)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.xxl)
                ClubDetailsAction(club: home.club.name, action: openDetails)
                    .padding(.top, Spacing.s)
            }
        }
    }

    private func nextLine(_ next: Occurrence, labels: DateLabels, serverNow: Date) -> String {
        let zone = home.club.zone
        return String(
            format: String(localized: "home.quiet.next"), next.star.displayName,
            labels.fullDate(
                next.localDate,
                includingYear: VisibleYear.needed(
                    for: next.localDate, serverNow: serverNow, clubZone: zone, device: device)),
            labels.time(next.revealAt, in: zone))
    }

    /// The same, with the year and the zone, as every spoken date (FQ44).
    private func nextSpoken(_ next: Occurrence, labels: DateLabels) -> String {
        let zone = home.club.zone
        return String(
            format: String(localized: "home.quiet.next.vo"), next.star.displayName,
            labels.fullDateTime(next.revealAt, in: zone), labels.zoneName(zone))
    }
}

/// H01-paused (handoff 3's frame, with handoff 5's body and handoff 6's spacing): "This club is
/// paused." in `utilityTitle` 32/35, 32 under the header, as a heading; "{clubName} needs another
/// member for new days." in `body` `secondaryText`, 24 under it (`homeTitleToBody`); "Memories
/// still shows the days you can access." the same, 16 under that (`homeBodyToSecondary`). View
/// Memories and Club details are pinned at the foot (`HomePausedActions`). No past day card:
/// handoff 3's frame has none.
struct HomePaused: View {
    let club: String
    let heading: AccessibilityFocusState<TabFocus?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("home.paused.title")
                .textRole(.utilityTitle)
                .foregroundStyle(Palette.primaryText)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused(heading, equals: .heading)
                .padding(.top, Spacing.xxxl)
            Text(verbatim: String(format: String(localized: "home.paused.body"), club))
                .textRole(.body)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxl)
            Text("home.paused.history")
                .textRole(.body)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.l)
        }
    }
}

/// H01-paused's two actions, pinned at the foot: View Memories, the primary action, which opens
/// the Memories tab, hinted "Show past days you can view in Kitchen table."
/// (`handoff6.a11y.viewMemories.hint`); and Club details under it, 8 below
/// (`primaryToSecondaryTargetGap`), which opens Club details.
struct HomePausedActions: View {
    let club: String
    let viewMemories: () -> Void
    let openDetails: () -> Void

    var body: some View {
        VStack(spacing: TabGap.primaryToSecondary) {
            Button(action: viewMemories) {
                Text("home.paused.memories")
            }
            .buttonStyle(.tadayoPrimary)
            .accessibilityHint(
                Text(
                    verbatim: String(format: String(localized: "home.paused.memories.hint"), club)
                ))
            ClubDetailsAction(club: club, underPrimary: true, action: openDetails)
        }
    }
}

/// The club's days when none is coming (`H01-confirm-days`, handoff 6's redraw, and
/// `H01-no-days`, handoff 12's frame 7): "The club’s days" in `utilityTitle` 32/35, 32 under the
/// header, as a heading; "Your club’s next scheduled day will appear here." in `body`
/// `secondaryText`, 24 under it (`homeTitleToBody`); Private drafts 16 under that
/// (`homeBodyToSecondary`), which shows and does nothing yet (B3, B4). Then, 24 down
/// (`captionsToPast`, as on a waiting Home), on no-days Home (`home`), the most recent past day
/// the viewer can read something in (`PastDayCard`), when the server sends one
/// (`handoff12.home.pastDayCard.scope`: "no-days"; `H01-no-days-past`), its Revisit doing nothing
/// until B5 (FQ85). H01-confirm-days has none (no `home`): frame 7, the scope's no-days Home, has
/// no own choice, so where that Home would put one waits for the next brief
/// (`docs/design/handoff-7/ios-lane-needs.md`, item 88); its Choose your day is pinned at the
/// foot (`ChooseDaysButton`). Either way there is no date, countdown or person of a day to come
/// (FQ134, T49).
struct HomeClubDays: View {
    let home: RootModel.ClubDaysHome?
    let heading: AccessibilityFocusState<TabFocus?>.Binding
    @Environment(\.deviceZone) private var device
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("home.days.title")
                .textRole(.utilityTitle)
                .foregroundStyle(Palette.primaryText)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityFocused(heading, equals: .heading)
                .padding(.top, Spacing.xxxl)
            Text("home.days.body")
                .textRole(.body)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxl)
            PrivateDraftsEntry(
                title: Text("drafts.title"), subtitle: Text("drafts.subtitle"), action: {}
            )
            .padding(.top, Spacing.l)
            if let home, let past = home.pastDay {
                PastDayCard(
                    star: past.star.displayName,
                    isViewer: past.star.membershipID == home.club.myMembershipID,
                    date: past.localDate,
                    includingYear: VisibleYear.needed(
                        for: past.localDate, serverNow: home.serverClock.now(at: .now),
                        clubZone: home.club.zone, device: device),
                    labels: DateLabels(locale: locale), revisit: {}
                )
                .padding(.top, Spacing.xxl)
            }
        }
    }
}

/// Choose your day, or Choose your days when the proposal gives each member more than one
/// (`handoff5.home.confirm.action.one`, `.many`), hinted "Review your choices in the proposed
/// week.": it opens the day picker (G04, `DayPickerScreen`) over Home.
struct ChooseDaysButton: View {
    let daysPerMember: Int
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Text(daysPerMember > 1 ? "home.days.choose.many" : "home.days.choose.one")
        }
        .buttonStyle(.tadayoPrimary)
        .accessibilityHint(Text("home.days.choose.hint"))
    }
}

/// H01-access-lost, F01-access-lost and M01-access-lost (handoff 6's frames; Friends takes the
/// form in words): a club the viewer can no longer open, under the wordmark header, with nothing
/// of the club (T9, spec 29). "This club is no longer available." in `emptyTitle` 25/30, 32 under
/// the header, and "Choose a club to continue." 24 under it, read as one heading (handoff 6's
/// `denied.group.vo`). Choose a club is pinned at the foot, the one primary action, opening the
/// switcher; no other club is put in its place unannounced (`deniedHeader.selectedId`).
struct ClubLost: View {
    let heading: AccessibilityFocusState<TabFocus?>.Binding

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("home.lost.title")
                .textRole(.emptyTitle)
                .foregroundStyle(Palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text("home.lost.body")
                .textRole(.body)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xxl)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Self.spoken))
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused(heading, equals: .heading)
        .padding(.top, Spacing.xxxl)
    }

    /// The title and the line, as VoiceOver reads them, and as they're said when they show.
    static var spoken: String {
        "\(String(localized: "home.lost.title")) \(String(localized: "home.lost.body"))"
    }
}
