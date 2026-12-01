import SwiftUI
import TadayoCore
import TadayoDesign

/// The club's week as a club tab's stack shows it, bound to its model (`RootModel.clubWeek(_:)`):
/// it reads the week the first time it shows, and again on Retry; each time it shows again (back
/// from the day picker) it reads the week again quietly, keeping what's on screen while it reads
/// (`ClubWeekModel.refresh`). A read cancelled while it stays is made again, as Club details' is.
/// Choose your day and the viewer's own confirmed row open the day picker (`openPicker`); View
/// local times opens the sheet, which reads the times each time it opens. Once the model closes
/// (a not found), the sheet closes with the screens (`TabsView`; `docs/plans/ios-b2-club-week.md`
/// section 1).
struct ClubWeekDestination: View {
    let model: ClubWeekModel
    let openPicker: () -> Void
    @State private var asked = false
    @State private var showsTimes = false

    var body: some View {
        ClubWeekScreen(
            week: model.week, deviceZone: model.deviceZone, retry: { await model.load() },
            openPicker: openPicker, showTimes: { showsTimes = true }
        )
        .task {
            guard !asked else { return await model.refresh() }
            asked = true
            await model.load()
            if Task.isCancelled { asked = false }
        }
        .sheet(isPresented: $showsTimes) {
            LocalTimesDestination(model: model)
        }
        .onChange(of: model.closed) { _, closed in
            if closed { showsTimes = false }
        }
    }
}

/// The local-times sheet bound to the club's week's model: it reads the times as it opens, and
/// again on Retry, and shows loading until its own read has started, never what an earlier opening
/// left in the model.
struct LocalTimesDestination: View {
    let model: ClubWeekModel
    @Environment(\.dismiss) private var dismiss
    @State private var asked = false

    var body: some View {
        LocalTimesSheet(
            times: asked ? model.times : .loading, club: model.club.name,
            retry: { await model.loadTimes() }, done: { dismiss() }
        )
        .task {
            guard !asked else { return }
            asked = true
            await model.loadTimes()
            if Task.isCancelled { asked = false }
        }
    }
}

/// G05-schedule, the club's week (`docs/plans/ios-b2-club-week.md` section 3; handoff 6's
/// `G05-schedule` and `G05-schedule-choose-own`, with handoff 12's words), pushed with the inline
/// title "Schedule", the system's Back and no tab bar, as every pushed club screen:
/// - "The club’s week" in `utilityTitle` 32/35, as a heading, 20 under the bar;
/// - 12 under it the club line ("Sunday people · New York") and, 4 under that, the hours, both
///   `metadata` `secondaryText`, read as one group ("Sunday people. New York. 7 AM to 1 AM the
///   next morning.", handoff 12's `calendar.context.vo`);
/// - for a paused club, 12 under the hours, "New days are paused." in `metadata`
///   `secondaryText` (handoff 3's `G05.schedule.paused`; FQ16);
/// - 24 under that, "Choose your day" (or days) while the open proposal says the viewer still
///   chooses (`ChooseOwnCard`);
/// - 16 under the card, or 24 under the hours, Monday to Saturday (`WeekRow`), then Sunday's
///   Revisit row; the viewer's own row, while the open proposal says they have confirmed, ends in
///   a chevron and opens the reopened picker ("View your confirmed Monday.");
/// - 24 under Sunday, View local times, a text action at the leading edge, scrolling with the
///   week (the needs list's item 99).
///
/// Each row reads as one element: "Monday. Ben, you. Confirmed." for a member's day (handoff 6's
/// `calendar.week.assigned.vo`, which handoff 12 maps every G05 row reading to), "Friday. No
/// reveal scheduled." for a day nobody holds, "Friday. Contested. No reveal scheduled." for a
/// contested one, never a name the server didn't give (FQ46, FQ48). Nothing on it counts anyone
/// or says who hasn't confirmed (T15, T33), and there is no next date, Next up or signal of
/// anything added (`weekRows.nextDates`, `.nextUp`, `.contentSignals`: false).
///
/// While the week loads, the loading form (`ClubLoading`); after it fails, the pushed screens'
/// failure form (`ClubLoadFailure`), with the lane's words (the needs list's item 102).
struct ClubWeekScreen: View {
    let week: ClubWeekModel.Week
    let deviceZone: TimeZone
    let retry: @MainActor () async -> Void
    var openPicker: () -> Void = {}
    var showTimes: () -> Void = {}
    @Environment(\.locale) private var locale

    var body: some View {
        content
            .navigationTitle(Text("details.schedule"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .tabBar)
    }

    @ViewBuilder private var content: some View {
        switch week {
        case .loading:
            ClubLoading(label: "load.schedule.loading")
        case .failed(let failure):
            ClubLoadFailure(
                title: "load.schedule.title", failure: failure,
                retryHint: "load.schedule.retryHint", retry: retry)
        case .loaded(let shown):
            ClubColumn {
                loaded(
                    shown,
                    words: ClubWeekWords(club: shown.club, labels: DateLabels(locale: locale)))
            }
        }
    }

    private func loaded(_ shown: ClubWeekShown, words: ClubWeekWords) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("schedule.title")
                .textRole(.utilityTitle)
                .foregroundStyle(Palette.primaryText)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(verbatim: words.clubLine)
                Text(verbatim: ClubWords.scheduleLine)
            }
            .textRole(.metadata)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: words.contextSpoken))
            .padding(.top, Spacing.m)
            if shown.paused {
                Text("schedule.paused")
                    .textRole(.metadata)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Spacing.m)
            }
            if let chooseOwn = shown.chooseOwn {
                ChooseOwnCard(
                    title: chooseOwn == .many ? "home.days.choose.many" : "home.days.choose.one",
                    action: openPicker
                )
                .padding(.top, Spacing.xxl)
            }
            VStack(spacing: 0) {
                ForEach(shown.rows) { row in
                    weekRow(row, words: words)
                }
                WeekRow(
                    weekday: words.sunday, name: String(localized: "picker.sunday"),
                    detail: String(localized: "picker.noReveal")
                )
                .accessibilityLabel(Text(verbatim: words.sundaySpoken))
            }
            .padding(.top, shown.chooseOwn == nil ? Spacing.xxl : Spacing.l)
            Button(action: showTimes) {
                Text("schedule.localAction")
            }
            .buttonStyle(.tadayoText)
            .accessibilityHint(Text(verbatim: words.localActionHint(deviceZone: deviceZone)))
            .padding(.top, Spacing.xxl)
        }
    }

    @ViewBuilder private func weekRow(_ row: ClubWeekShown.Row, words: ClubWeekWords) -> some View {
        let face = words.face(of: row)
        let drawn = WeekRow(
            weekday: words.weekday(row.weekday), name: face.name, detail: face.detail,
            disclosure: row.opensPicker)
        if row.opensPicker {
            Button(action: openPicker) {
                // The whole row takes the tap, its gaps and padding too, as every row in the app
                // that opens something does: the row's own layers are text and a clear frame.
                drawn.contentShape(Rectangle())
            }
            .buttonStyle(.unchangedWhenPressed)
            .accessibilityLabel(Text(verbatim: face.spoken))
            .accessibilityHint(Text(verbatim: words.ownHint(row.weekday)))
        } else {
            drawn
                .accessibilityLabel(Text(verbatim: face.spoken))
        }
    }
}

/// The club's week's "Choose your day" (or days; handoff 5's `schedule.chooseOwn`, which handoff
/// 12 maps to Home's `home.confirm.action.one` and `.many`), as `G05-schedule-choose-own` draws
/// it: a `surface` card 50 high across the column, its title in `row` 17/22 bold 16 in, and the
/// drafts card's chevron 12 in from the trailing edge. The whole card is one button with no hint,
/// as the frame's controls list says ("hint: None"); it opens the day picker.
struct ChooseOwnCard: View {
    let title: LocalizedStringResource
    let action: () -> Void
    @ScaledMetric(relativeTo: TypeRole.row.textStyle)
    private var chevronBox = Size.draftsChevronBox
    @ScaledMetric(relativeTo: TypeRole.row.textStyle) private var chevron = Size.draftsChevron

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                Text(title)
                    .textRole(.row)
                    .foregroundStyle(Palette.primaryText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: chevron))
                    .foregroundStyle(Palette.secondaryText)
                    .frame(width: chevronBox, height: chevronBox)
                    .accessibilityHidden(true)
            }
            .padding(.leading, Spacing.l)
            .padding(.trailing, Spacing.m)
            .padding(.vertical, Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Size.chooseOwnCardMinHeight)
            .background(Palette.surface, in: RoundedRectangle(cornerRadius: Radius.surface))
            .contentShape(RoundedRectangle(cornerRadius: Radius.surface))
        }
        .buttonStyle(.unchangedWhenPressed)
    }
}

/// G05-local-times, the local-times sheet (`docs/plans/ios-b2-club-week.md` section 3; handoff 6's
/// frames, in handoff 12's local-first order): a native sheet with its own inline navigation bar
/// holding only Done at the trailing edge, and under it "Times in your time zone" as the content's
/// heading, 25/30 bold `primaryText` (`emptyTitle`, as the club switcher's sheet has its title), as
/// handoff 6's frames draw it (V-15). It wraps at the largest text, where a native large title cuts
/// it short ("Times in yo…", `ios` run 46614099436), and scrolls with the blocks, under the
/// system's hard scroll edge once they pass under the bar (`scrollEdgeEffectStyle(.hard, for:
/// .top)`). 16 under the heading, the club's name in `metadata` `secondaryText`; 24 under it the
/// blocks (`LocalTimesBlock`), the open day first with "Open now", then each other member's next
/// day in time order, 32 under each block a full-width separator and 12 under that the next. No
/// count, and nothing for a member with no next day (T15, T49). With no open day and no next day at
/// all (the first days before anyone has confirmed, say), 24 under the name "No reveal scheduled",
/// the week's own words for a day nobody has, in `metadata` `secondaryText`: built from spec, no
/// frame (`docs/design/handoff-7/ios-lane-needs.md`, item 106).
///
/// While the times load, the loading form; after they fail, the failure form with Retry pinned,
/// with the lane's words (the needs list's item 102). Neither carries the sheet's heading: the
/// failure form's own title names what failed, and the two don't stack.
struct LocalTimesSheet: View {
    let times: ClubWeekModel.Times
    let club: String
    let retry: @MainActor () async -> Void
    var done: () -> Void = {}
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: done) {
                            Text("local.done")
                        }
                    }
                }
        }
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var content: some View {
        switch times {
        case .loading:
            ClubLoading(label: "load.times.loading")
        case .failed(let failure):
            ClubLoadFailure(
                title: "load.times.title", failure: failure, retryHint: "load.times.retryHint",
                retry: retry)
        case .loaded(let local):
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("local.title")
                        .textRole(.emptyTitle)
                        .foregroundStyle(Palette.primaryText)
                        .accessibilityAddTraits(.isHeader)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: club)
                        .textRole(.metadata)
                        .foregroundStyle(Palette.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Spacing.l)
                    let words = LocalTimesWords(times: local, labels: DateLabels(locale: locale))
                    if local.blocks.isEmpty {
                        Text("local.empty")
                            .textRole(.metadata)
                            .foregroundStyle(Palette.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, Spacing.xxl)
                    }
                    ForEach(Array(local.blocks.enumerated()), id: \.element.id) { index, block in
                        if index > 0 {
                            Rectangle()
                                .fill(Palette.separator)
                                .frame(height: Size.separatorWidth)
                                .padding(.top, Spacing.xxxl)
                                .accessibilityHidden(true)
                        }
                        LocalTimesBlock(block: block, words: words)
                            .padding(.top, index == 0 ? Spacing.xxl : Spacing.m)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.inset)
                .padding(.bottom, Spacing.xxxl)
            }
            // The system's nearly opaque boundary under the bar once the blocks scroll under Done,
            // so Done never sits on a line of dates: with no title in the bar, the automatic
            // effect left the lines running through Done's glass (`G05-local-times-end-xl`, `ios`
            // run 46626426494), where the bars with a title draw this boundary (iOS 26).
            .scrollEdgeEffectStyle(.hard, for: .top)
            .background { Palette.canvas.ignoresSafeArea() }
        }
    }
}

/// One block of the local-times sheet: its title ("Debby’s Friday", or "Your Monday") in `row`
/// 17/22 bold, with "Open now" in `metadata` `secondaryText` at the trailing edge for the open
/// day; 8 under it each zone's label in `metadata` bold ("Your time · London", then "Club time ·
/// New York"; or "Club and your time · New York" at home) and, 4 apart under it, its two lines
/// in `metadata` `secondaryText` ("Opens Friday, November 6, 2026 · 12 PM", "Closes …"), 12
/// between the zones. Every date has its year, and each is the instant's own in its zone (handoff
/// 12's `fullYearAlways`, handoff 6's `zoneSource`). At the accessibility sizes the title and
/// "Open now" stack and the lines wrap (`AX5`). It reads as one element (handoff 12's
/// `local.travelling.vo` or `local.sameZone.vo`, after "Open now." for the open day).
struct LocalTimesBlock: View {
    let block: LocalTimes.Block
    let words: LocalTimesWords
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            heading
            VStack(alignment: .leading, spacing: Spacing.m) {
                ForEach(words.zones(of: block), id: \.label) { zone in
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(verbatim: zone.label)
                            .textRole(.fieldLabel)
                            .foregroundStyle(Palette.secondaryText)
                        Group {
                            Text(verbatim: words.opens(zone.times))
                            Text(verbatim: words.closes(zone.times))
                        }
                        .textRole(.metadata)
                        .foregroundStyle(Palette.secondaryText)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: words.spoken(block)))
    }

    @ViewBuilder private var heading: some View {
        let title = Text(verbatim: words.title(of: block))
            .textRole(.row)
            .foregroundStyle(Palette.primaryText)
            .fixedSize(horizontal: false, vertical: true)
        if block.isOpen {
            let open = Text("local.open")
                .textRole(.metadata)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    title
                    open
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                    title.frame(maxWidth: .infinity, alignment: .leading)
                    open
                }
            }
        } else {
            title
        }
    }
}

/// The club's week's words, from handoffs 5, 6 and 12's copy keys, with the club's and the
/// members' names in them and the weekdays as the phone names them.
struct ClubWeekWords {
    let club: ClubRef
    let labels: DateLabels

    /// How a row of the week draws and reads.
    struct Face {
        var name: String?
        var detail: String?
        var spoken: String
    }

    private var zone: String {
        TimeZone(identifier: club.timezone).map(labels.zoneName) ?? club.timezone
    }

    /// "Sunday people · New York"
    var clubLine: String { DayPickerWords.words("picker.context", club.name, zone) }

    /// "Sunday people. New York. 7 AM to 1 AM the next morning."
    var contextSpoken: String {
        DayPickerWords.words("picker.context.vo", club.name, zone, ClubWords.scheduleLine)
    }

    var sunday: String { labels.sunday }

    var sundaySpoken: String { DayPickerWords.words("picker.row.sunday.vo", sunday) }

    func weekday(_ day: Weekday) -> String { labels.weekday(day) }

    /// A weekday's row: the member whose day it is in force ("Ben · You" for the viewer), or the
    /// day's state, never a name the server didn't give (FQ48).
    func face(of row: ClubWeekShown.Row) -> Face {
        let day = weekday(row.weekday)
        switch row.kind {
        case .member(let person, let isViewer):
            let shown =
                isViewer
                ? DayPickerWords.words("picker.person.self", person.displayName)
                : person.displayName
            let spoken =
                isViewer
                ? DayPickerWords.words("picker.person.self.vo", person.displayName)
                : person.displayName
            return Face(
                name: shown, spoken: DayPickerWords.words("schedule.week.assigned.vo", day, spoken))
        case .contested:
            return Face(
                name: String(localized: "picker.state.contested"),
                detail: String(localized: "picker.noReveal"),
                spoken: DayPickerWords.words("picker.row.publicContested.vo", day))
        case .empty:
            return Face(
                name: nil, detail: String(localized: "picker.noReveal"),
                spoken: DayPickerWords.words("picker.row.emptyRow.vo", day))
        }
    }

    /// "View your confirmed Monday.", the own row's hint (handoff 12's `calendar.week.own.hint`).
    func ownHint(_ day: Weekday) -> String {
        DayPickerWords.words("schedule.week.own.hint", weekday(day))
    }

    /// View local times' hint: "Show dated opening and closing times in London and New York.",
    /// the phone's zone first, as handoff 12 puts local time first; or "… in New York." at home
    /// (handoff 6's `schedule.localAction.hint` and `.sameZone.hint`), the zones compared by
    /// identifier (`selection`).
    func localActionHint(deviceZone: TimeZone) -> String {
        guard deviceZone.identifier != club.timezone else {
            return DayPickerWords.words("schedule.localAction.sameZone.hint", zone)
        }
        return DayPickerWords.words(
            "schedule.localAction.hint",
            [labels.zoneName(deviceZone), zone].formatted(.list(type: .and)))
    }
}

/// The local-times sheet's words (handoffs 6 and 12's `local.*`), each date and time from the
/// server's instants in its own zone (`LocalTimes.Block.times(in:labels:)`).
struct LocalTimesWords {
    let times: LocalTimes
    let labels: DateLabels

    /// One zone of a block: its label and its times.
    struct Zone {
        let label: String
        let times: ZoneTimes
    }

    /// "Debby’s Friday" (spec 03), or "Your Monday" for the viewer's own (`occasion.self`): the
    /// weekday of the occurrence's own date in the club's zone.
    func title(of block: LocalTimes.Block) -> String {
        let date = block.occurrence.localDate
        return block.isViewer
            ? DayPickerWords.words("local.occasion.self", labels.weekday(date))
            : labels.personDay(name: block.occurrence.star.displayName, date: date)
    }

    /// Travelling, the phone's zone first, then the club's (handoff 12's `timeOrder`); at home,
    /// one zone for both.
    func zones(of block: LocalTimes.Block) -> [Zone] {
        let club = block.times(in: times.clubZone, labels: labels)
        guard !times.sameZone else {
            return [Zone(label: DayPickerWords.words("local.sameZone", club.zoneName), times: club)]
        }
        let device = block.times(in: times.deviceZone, labels: labels)
        return [
            Zone(label: DayPickerWords.words("local.yourZone", device.zoneName), times: device),
            Zone(label: DayPickerWords.words("local.clubZone", club.zoneName), times: club),
        ]
    }

    /// "Opens Friday, November 6, 2026 · 12 PM"
    func opens(_ times: ZoneTimes) -> String {
        DayPickerWords.words("local.opens", times.opensDate, times.opensTime)
    }

    /// "Closes Saturday, November 7, 2026 · 6 AM"
    func closes(_ times: ZoneTimes) -> String {
        DayPickerWords.words("local.closes", times.closesDate, times.closesTime)
    }

    /// The block as VoiceOver reads it, after "Open now." for the open day.
    func spoken(_ block: LocalTimes.Block) -> String {
        let title = title(of: block)
        let club = block.times(in: times.clubZone, labels: labels)
        let details: String
        if times.sameZone {
            details = DayPickerWords.words(
                "local.sameZone.vo", title, club.zoneName, club.opensSpoken, club.closesSpoken)
        } else {
            let device = block.times(in: times.deviceZone, labels: labels)
            details = DayPickerWords.words(
                "local.travelling.vo", title, device.zoneName, device.opensSpoken,
                device.closesSpoken, club.zoneName, club.opensSpoken, club.closesSpoken)
        }
        guard block.isOpen else { return details }
        return DayPickerWords.words(
            "local.openStatus.vo", String(localized: "local.open"), details)
    }
}
