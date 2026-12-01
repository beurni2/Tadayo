import SwiftUI
import TadayoCore
import TadayoDesign

/// What the day picker does: a weekday's row chooses it (or removes it), Confirm confirms the
/// days held, and Not now or Done leaves.
struct DayPickerActions {
    var choose: @MainActor (Weekday) async -> Void = { _ in }
    var confirm: @MainActor () async -> Void = {}
    var leave: @MainActor () -> Void = {}
}

/// The day picker as a club tab's stack shows it, bound to its model (`RootModel.dayPicker()`):
/// the screen follows the model's proposal, phase, action out and line as they change. Once the
/// model closes (the proposal ended or no longer includes the viewer, the club answered not found,
/// or the session ended) the tabs are told, once, and take it off, as Not now and Done do; Home
/// reads again as it leaves (`TabsView`; `docs/plans/ios-b2-choose-days.md` section 1).
struct DayPickerDestination: View {
    let model: DayPickerModel
    let leave: @MainActor () -> Void

    var body: some View {
        DayPickerScreen(
            shown: model.shown, club: model.club, viewerName: model.viewerName,
            lines: model.lines,
            actions: DayPickerActions(
                choose: { await model.choose($0) }, confirm: { await model.confirm() },
                leave: leave)
        )
        .onChange(of: model.phase == .closed) { _, closed in
            if closed { leave() }
        }
    }
}

/// G04, the day picker (`docs/plans/ios-b2-choose-days.md` section 3; handoff 6's redraws of
/// `G04-one-day` and `G04-two-days` and handoff 12's frames 1 to 6, 19 and 20), pushed over Home
/// or the club's week with the inline title "Your day" or "Your days", the system's Back and no
/// tab bar.
///
/// Choosing (`DayPickerModel.Phase.choosing`), under the bar as the frames draw it:
/// - "Choose your day" (or days) in `utilityTitle` 32/35, as a heading;
/// - 12 under it, the club line "{club} · {zone}" and, 4 under that, the hours, both `metadata`
///   `secondaryText`, read as one group ("Sunday people. New York. 7 AM to 1 AM the next
///   morning.", `handoff12.calendar.context.vo`);
/// - 12 under them, the instruction in `body` `primaryText` and, 4 under it, the help in
///   `metadata` `secondaryText`: the one-day or two-day words, "Starts in the week after you
///   confirm." in a new member's pick, or, for a viewer holding a contested day, "{weekday} is
///   contested." with "Choose another day to confirm, or keep your choice.";
/// - 16 under the help, a line (`InlineError`), which VoiceOver says once, politely, with its focus
///   left where it was; a confirmation refused because its day became contested puts its line in
///   the help's place (handoff 6's `G04-confirm-refused`);
/// - 16 under the help, or 8 under a line, a row for each weekday Monday to Saturday, 4 apart
///   (`DayChoiceRow`), then Sunday's Revisit row;
/// - Confirm pinned at the foot, growing with the text while the rest scrolls; Not now at the
///   bar's trailing edge ("Return without confirming.").
///
/// A row is a button only while it can be used: a day the viewer holds, or one they can choose
/// (`DayPickerModel.Row.isEnabled`). Nothing can be tapped while a command or a read is out, and
/// nothing is drawn as chosen before the server says so. Each row reads as one element, its
/// label and hint the contracts' (handoffs 5, 6 and 12), selected where the viewer holds it.
///
/// After confirming (`.receipt`, handoff 12's frame 1, handoff 6's `G04-confirmed-many` and
/// handoff 5's `G04-confirmed-others`): "Your day is confirmed." (or days), 24 under it each
/// confirmed day's "Your {weekday} starts on {date}." with the server's first date and its year,
/// or "Confirmed days will go ahead." when a day is contested or a date wasn't sent (T49); 16
/// under that the club line and hours; 24 under them the club's week read-only (`WeekRow`), and
/// Done pinned. VoiceOver's focus moves to the title as it shows.
///
/// Reopened (`.reopened`, handoff 12's frame 2): the receipt's title, 12 under it the club line
/// and hours, 24 under them "Your {weekday} stays the same each week." with one day each, 16
/// under that the rows read-only in the picker's form, and Done ("Return to the screen you came
/// from.").
///
/// Nothing on it counts anyone or says who hasn't confirmed (T15, T33): a name shows only where
/// the server gave it to this viewer (FQ46, FQ48).
struct DayPickerScreen: View {
    let shown: DayPickerModel.Shown
    let club: ClubRef
    let viewerName: String
    /// How many lines the picker has shown: each new one is said once.
    var lines = 0
    var actions = DayPickerActions()
    @AccessibilityFocusState private var titleFocused: Bool
    @Environment(\.locale) private var locale

    private var words: DayPickerWords {
        DayPickerWords(
            club: club, viewerName: viewerName, labels: DateLabels(locale: locale),
            daysPerMember: shown.proposal.daysPerMember)
    }

    /// The picker's own form: choosing, or closing while it slides away.
    private var picking: Bool { shown.phase == .choosing || shown.phase == .closed }

    var body: some View {
        SetupScroll {
            switch shown.phase {
            case .choosing, .closed: choosing
            case .receipt: receipt
            case .reopened: reopened
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SetupFooter(bottom: Spacing.s) { footer }
        }
        .navigationTitle(Text(words.nav))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if picking {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        actions.leave()
                    } label: {
                        Text("picker.notNow")
                    }
                    .accessibilityHint(Text("picker.notNow.hint"))
                }
            }
        }
        // Once for each line as it shows (handoff 12's `G04-day-taken`: "announced once").
        .onChange(of: lines) { _, _ in
            if let line = shown.line {
                Announcement.post(words.line(line), politely: true)
            }
        }
        // Once, as a confirmation starts (`handoff12.calendar.confirm.busy.vo`).
        .announcing(confirming.map(words.confirmingSpoken), politely: true)
        // The receipt, or the picker reopened by a read, in place of the picker: VoiceOver's
        // focus goes to its title, so it isn't left on a control that's gone.
        .onChange(of: picking) { _, now in
            if !now { titleFocused = true }
        }
    }

    /// The days a confirmation out names.
    private var confirming: [Weekday]? {
        if case .confirming(let days)? = shown.busy { days } else { nil }
    }

    // MARK: The three forms

    @ViewBuilder private var choosing: some View {
        title(words.title)
        context.padding(.top, Spacing.m)
        let refusedInPlace = shown.line.map(DayPickerWords.replacesHelp) ?? false
        Text(verbatim: instruction)
            .textRole(.body)
            .foregroundStyle(Palette.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, Spacing.m)
        if let line = shown.line, refusedInPlace {
            InlineError(Text(verbatim: words.line(line)))
                .padding(.top, Spacing.xs)
        } else {
            Text(verbatim: help)
                .textRole(.metadata)
                .foregroundStyle(Palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Spacing.xs)
            if let line = shown.line {
                InlineError(Text(verbatim: words.line(line)))
                    .padding(.top, Spacing.l)
            }
        }
        dayRows
            .padding(.top, shown.line == nil ? Spacing.l : Spacing.s)
    }

    @ViewBuilder private var receipt: some View {
        title(words.confirmedTitle)
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let dates = shown.firstDates {
                ForEach(dates, id: \.weekday) { first in
                    secondary(words.starts(first))
                }
            } else {
                secondary(String(localized: "picker.confirmed.body"))
            }
        }
        .padding(.top, Spacing.xxl)
        context.padding(.top, Spacing.l)
        VStack(spacing: 0) {
            ForEach(shown.rows) { row in
                weekRow(row)
            }
            WeekRow(
                weekday: words.sunday, name: String(localized: "picker.sunday"),
                detail: String(localized: "picker.noReveal")
            )
            .accessibilityLabel(Text(verbatim: words.sundaySpoken))
        }
        .padding(.top, Spacing.xxl)
    }

    @ViewBuilder private var reopened: some View {
        title(words.confirmedTitle)
        context.padding(.top, Spacing.m)
        if shown.proposal.daysPerMember == 1, let day = shown.proposal.myDays.first {
            secondary(words.staysTheSame(day))
                .padding(.top, Spacing.xxl)
        }
        dayRows
            .padding(.top, Spacing.l)
    }

    // MARK: Parts

    private func title(_ words: String) -> some View {
        Text(verbatim: words)
            .textRole(.utilityTitle)
            .foregroundStyle(Palette.primaryText)
            .accessibilityAddTraits(.isHeader)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityFocused($titleFocused)
    }

    private func secondary(_ words: String) -> some View {
        Text(verbatim: words)
            .textRole(.body)
            .foregroundStyle(Palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The club line and the hours, read as one group, so the zone isn't said twice.
    private var context: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(verbatim: words.clubLine)
            Text(verbatim: ClubWords.scheduleLine)
        }
        .textRole(.metadata)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: words.contextSpoken))
    }

    /// The instruction: the viewer's contest, or the one-day or two-day words.
    private var instruction: String {
        let contested = shown.contested
        if !contested.isEmpty { return words.contestedLine(contested) }
        return String(
            localized: shown.proposal.daysPerMember > 1 ? "picker.many.body" : "picker.one.body")
    }

    /// The help: the contest's, a new member's start, or the usual.
    private var help: String {
        if !shown.contested.isEmpty { return String(localized: "picker.contested.help") }
        if shown.proposal.reason == .membershipChange {
            return String(localized: "picker.newMember")
        }
        return String(localized: "picker.help")
    }

    /// Monday to Saturday in the picker's form, 4 apart, then Sunday's Revisit row.
    private var dayRows: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(shown.rows) { row in
                dayRow(row)
            }
            DayChoiceRow(
                weekday: words.sunday, primary: .init(String(localized: "picker.sunday")),
                detail: .line(String(localized: "picker.noReveal"))
            )
            .accessibilityLabel(Text(verbatim: words.sundaySpoken))
        }
    }

    @ViewBuilder private func dayRow(_ row: DayPickerModel.Row) -> some View {
        let face = words.face(of: row, choosing: picking)
        let drawn = DayChoiceRow(
            weekday: words.weekday(row.weekday), primary: face.primary, holders: face.holders,
            detail: face.detail, fill: face.fill, accessory: face.accessory)
        if picking, row.isEnabled {
            Button {
                Task { await actions.choose(row.weekday) }
            } label: {
                drawn
            }
            .buttonStyle(.unchangedWhenPressed)
            .disabled(shown.busy != nil || shown.phase != .choosing)
            .accessibilityLabel(Text(verbatim: face.spoken))
            .accessibilityHint(Text(verbatim: face.hint ?? ""))
            .accessibilityAddTraits(row.isSelected ? .isSelected : [])
        } else {
            drawn
                .accessibilityLabel(Text(verbatim: face.spoken))
                .accessibilityHint(Text(verbatim: face.hint ?? ""))
                .accessibilityAddTraits(row.isSelected && picking ? .isSelected : [])
        }
    }

    private func weekRow(_ row: DayPickerModel.Row) -> some View {
        let face = words.weekFace(of: row)
        return WeekRow(weekday: words.weekday(row.weekday), name: face.name, detail: face.detail)
            .accessibilityLabel(Text(verbatim: face.spoken))
    }

    // MARK: The foot

    @ViewBuilder private var footer: some View {
        if picking {
            confirmButton
        } else {
            Button {
                actions.leave()
            } label: {
                Text("picker.done")
            }
            .buttonStyle(.tadayoPrimary)
            .accessibilityHint(
                shown.phase == .reopened ? Text("picker.done.hint") : Text(verbatim: ""))
        }
    }

    /// Confirm {weekdays}, available while the viewer holds exactly their days and none is
    /// contested; otherwise shown unavailable, with words that say why. While the confirmation is
    /// out, "Confirming…" with the system's indicator, spoken "Confirming {weekdays}"; while a
    /// choice or a read is out, it waits in its idle look.
    private var confirmButton: some View {
        let face = words.confirmFace(shown)
        return Button {
            Task { await actions.confirm() }
        } label: {
            Text(
                verbatim: confirming == nil ? face.label : String(localized: "picker.confirm.busy"))
        }
        .buttonStyle(
            .tadayoPrimary(isBusy: confirming != nil, waits: shown.busy != nil && face.available)
        )
        .disabled(!face.available || shown.busy != nil)
        .accessibilityLabel(
            Text(verbatim: confirming.map(words.confirmingLabel) ?? face.label)
        )
        .accessibilityHint(Text(verbatim: confirming == nil ? face.hint : ""))
        .accessibilityInputLabels([Text(verbatim: face.label)])
    }
}

/// The day picker's words, from handoffs 3, 5, 6 and 12's copy keys (the catalog's `picker.*`),
/// with the club's, the viewer's and the members' names in them, the weekdays as the phone names
/// them and the server's first dates in the phone's own form (FQ44).
struct DayPickerWords {
    let club: ClubRef
    let viewerName: String
    let labels: DateLabels
    let daysPerMember: Int

    /// How a picker row draws and reads.
    struct Face {
        var primary: DayChoiceRow.Primary?
        var holders: String?
        var detail: DayChoiceRow.Detail = .none
        var fill: DayChoiceRow.Fill = .none
        var accessory: DayChoiceRow.Accessory = .none
        var spoken: String
        var hint: String?
    }

    /// How a row of the receipt's week draws and reads.
    struct WeekFace {
        var name: String?
        var detail: String?
        var spoken: String
    }

    /// Confirm's words and whether it's available.
    struct ConfirmFace {
        var label: String
        var hint: String
        var available: Bool
    }

    var nav: String {
        String(localized: daysPerMember > 1 ? "picker.nav.many" : "picker.nav.one")
    }

    var title: String {
        String(localized: daysPerMember > 1 ? "picker.title.many" : "picker.title.one")
    }

    var confirmedTitle: String {
        String(
            localized: daysPerMember > 1
                ? "picker.confirmed.title.many" : "picker.confirmed.title.one")
    }

    private var zone: String {
        TimeZone(identifier: club.timezone).map(labels.zoneName) ?? club.timezone
    }

    /// "Sunday people · New York"
    var clubLine: String { Self.words("picker.context", club.name, zone) }

    /// "Sunday people. New York. 7 AM to 1 AM the next morning."
    var contextSpoken: String {
        Self.words("picker.context.vo", club.name, zone, ClubWords.scheduleLine)
    }

    var sunday: String { labels.sunday }

    var sundaySpoken: String { Self.words("picker.row.sunday.vo", sunday) }

    func weekday(_ day: Weekday) -> String { labels.weekday(day) }

    /// "Monday", or "Monday and Thursday".
    func days(_ days: [Weekday]) -> String { ClubWords.days(days) ?? "" }

    /// "Friday is contested.", or "Monday and Thursday are contested."
    func contestedLine(_ contested: [Weekday]) -> String {
        Self.words(
            contested.count > 1 ? "picker.contested.other" : "picker.contested.one",
            days(contested))
    }

    /// "Ben · You"
    private var viewerShown: String { Self.words("picker.person.self", viewerName) }

    /// "Ben, you"
    private var viewerSpoken: String { Self.words("picker.person.self.vo", viewerName) }

    private func isViewer(_ person: Person) -> Bool {
        person.membershipID == club.myMembershipID
    }

    /// A contest's holders as they show, the viewer marked before the list is formed: "Ben · You
    /// and Debby", "Ben and Debby · You".
    private func holdersShown(_ holders: [Person]) -> String {
        holders.map {
            isViewer($0) ? Self.words("picker.person.self", $0.displayName) : $0.displayName
        }
        .formatted(.list(type: .and))
    }

    /// The same as VoiceOver reads it, each name followed by a full stop: "Ben, you. Debby."
    private func holdersSpoken(_ holders: [Person]) -> String {
        holders.map {
            (isViewer($0) ? Self.words("picker.person.self.vo", $0.displayName) : $0.displayName)
                + "."
        }
        .joined(separator: " ")
    }

    /// A weekday's row in the picker's form, while choosing (`choosing`) or read-only, reopened.
    func face(of row: DayPickerModel.Row, choosing: Bool) -> Face {
        let day = weekday(row.weekday)
        let chooseHint = row.isEnabled ? Self.words("picker.row.choose.hint", day) : nil
        let state = { (key: String.LocalizationValue) in String(localized: key) }
        switch row.kind {
        case .own:
            return Face(
                primary: .init(viewerShown), detail: .line(state("picker.state.own")), fill: .own,
                accessory: .selected, spoken: Self.words("picker.row.own.vo", day, viewerSpoken),
                hint: daysPerMember > 1
                    ? Self.words("picker.row.own.hint", day)
                    : String(localized: "picker.row.own.one.hint"))
        case .ownConfirmed:
            return Face(
                primary: .init(viewerShown), detail: .line(state("picker.state.confirmed")),
                fill: .ownConfirmed, accessory: .check,
                spoken: Self.words("picker.row.ownConfirmed.vo", day, viewerSpoken))
        case .taken(let owner):
            return Face(
                primary: owner.map { .init($0.displayName) },
                detail: .line(state("picker.state.confirmed")), accessory: .check,
                spoken: owner.map { Self.words("picker.row.taken.vo", day, $0.displayName) }
                    ?? Self.words("picker.row.takenUnnamed.vo", day),
                hint: choosing ? String(localized: "picker.row.taken.hint") : nil)
        case .heldBy(let holder) where choosing:
            return Face(
                primary: .init(holder.displayName), detail: .tag, accessory: .empty,
                spoken: Self.words(
                    row.isEnabled ? "picker.row.proposed.vo" : "picker.row.proposedHeld.vo", day,
                    holder.displayName),
                hint: chooseHint)
        case .available(let suggested) where choosing:
            return Face(
                primary: .init(state("picker.state.available"), isBold: false),
                detail: suggested ? .line(state("picker.state.proposedForYou")) : .none,
                accessory: .empty,
                spoken: Self.words(
                    suggested ? "picker.row.earlierSelf.vo" : "picker.row.available.vo", day),
                hint: chooseHint)
        case .heldBy, .available:
            // Reopened: a day nobody confirmed has no reveal, and no name (FQ48).
            return Face(
                primary: nil, detail: .line(state("picker.noReveal")),
                spoken: Self.words("picker.row.emptyRow.vo", day))
        case .contested(let holders):
            return Face(
                primary: .init(state("picker.state.contested")), holders: holdersShown(holders),
                detail: .line(state("picker.state.own")), fill: .contested, accessory: .selected,
                spoken: Self.words("picker.row.contested.vo", day, holdersSpoken(holders)),
                // With two days each, its tap removes it, as any held day's does.
                hint: daysPerMember > 1
                    ? Self.words("picker.row.own.hint", day)
                    : String(localized: "picker.row.contested.hint"))
        case .contestedOther:
            return Face(
                primary: .init(state("picker.state.contested")),
                detail: .line(state("picker.noReveal")), fill: .contestedOther,
                accessory: choosing ? .empty : .none,
                spoken: Self.words(
                    choosing && row.isEnabled
                        ? "picker.row.contestedOther.vo" : "picker.row.publicContested.vo",
                    day),
                hint: row.isEnabled
                    ? Self.words("picker.row.contestedOther.hint", day) : nil)
        }
    }

    /// A weekday's row of the receipt's week (`handoff6.weekRows`): the member whose day it is,
    /// or the day's state; never a name the server didn't give a confirmed viewer (FQ48).
    func weekFace(of row: DayPickerModel.Row) -> WeekFace {
        let day = weekday(row.weekday)
        switch row.kind {
        case .own, .ownConfirmed:
            return WeekFace(
                name: viewerShown, spoken: Self.words("picker.week.assigned.vo", day, viewerSpoken))
        case .taken(let owner?):
            return WeekFace(
                name: owner.displayName,
                spoken: Self.words("picker.week.assigned.vo", day, owner.displayName))
        case .taken(nil):
            return WeekFace(
                name: nil, detail: String(localized: "picker.state.confirmed"),
                spoken: Self.words("picker.row.takenUnnamed.vo", day))
        case .heldBy, .available:
            return WeekFace(
                name: nil, detail: String(localized: "picker.noReveal"),
                spoken: Self.words("picker.row.emptyRow.vo", day))
        case .contested, .contestedOther:
            return WeekFace(
                name: String(localized: "picker.state.contested"),
                detail: String(localized: "picker.noReveal"),
                spoken: Self.words("picker.row.publicContested.vo", day))
        }
    }

    /// Confirm as `shown` leaves it.
    func confirmFace(_ shown: DayPickerModel.Shown) -> ConfirmFace {
        let held = shown.proposal.myDays
        if held.count < daysPerMember {
            return daysPerMember > 1
                ? ConfirmFace(
                    label: String(localized: "picker.confirm.incomplete.many"),
                    hint: String(localized: "picker.confirm.incomplete.many.hint"),
                    available: false)
                : ConfirmFace(
                    label: String(localized: "picker.confirm.incomplete.one"),
                    hint: String(localized: "picker.confirm.incomplete.one.hint"),
                    available: false)
        }
        let label = Self.words("picker.confirm", days(held))
        let contested = shown.contested
        if !contested.isEmpty {
            return ConfirmFace(
                label: label,
                hint: Self.words(
                    contested.count > 1
                        ? "picker.confirm.contested.hint.many" : "picker.confirm.contested.hint",
                    days(contested)),
                available: false)
        }
        return ConfirmFace(
            label: label,
            hint: String(
                localized: daysPerMember > 1
                    ? "picker.confirm.hint.many" : "picker.confirm.hint.one"),
            available: shown.canConfirm)
    }

    /// "Confirming Monday", Confirm's label while the confirmation is out.
    func confirmingLabel(_ days: [Weekday]) -> String {
        Self.words("picker.confirm.busy.label", self.days(days))
    }

    /// "Confirming your Monday.", said once as it starts.
    func confirmingSpoken(_ days: [Weekday]) -> String {
        Self.words("picker.confirm.busy.vo", self.days(days))
    }

    /// "Your Monday starts on November 9, 2026." with the server's date and its year.
    func starts(_ first: DayPickerModel.FirstDate) -> String {
        Self.words(
            "picker.confirmed.start", weekday(first.weekday),
            labels.dayMonth(first.date, includingYear: true))
    }

    /// "Your Monday stays the same each week."
    func staysTheSame(_ day: Weekday) -> String {
        Self.words("picker.ownConfirmed.body", weekday(day))
    }

    /// Whether `line` takes the help's place (handoff 6's `G04-confirm-refused`).
    static func replacesHelp(_ line: DayPickerModel.Line) -> Bool {
        if case .confirmContested = line { true } else { false }
    }

    /// A line's words. A taken day whose owner the server didn't name reads as any other
    /// refusal ("Try again.").
    func line(_ line: DayPickerModel.Line) -> String {
        switch line {
        case .chooseTaken(let day, let owner?):
            Self.words("picker.line.chooseTaken", weekday(day), weekday(day), owner)
        case .chooseTaken(let day, nil), .chooseFailed(let day, .other):
            Self.words("picker.line.choose.refused", weekday(day))
        case .chooseFailed(let day, .network):
            Self.words("picker.line.choose.network", weekday(day))
        case .confirmTaken(let day, let owner?):
            Self.words("picker.line.confirmTaken", weekday(day), weekday(day), owner)
        case .confirmTaken(let day, nil):
            Self.words("picker.line.confirm.refused", weekday(day))
        case .confirmContested(let day):
            Self.words("picker.line.confirmContested", weekday(day))
        case .weekChanged:
            String(localized: "picker.line.weekChanged")
        case .confirmFailed(let days, .network):
            Self.words("picker.line.confirm.network", self.days(days))
        case .confirmFailed(let days, .other):
            Self.words("picker.line.confirm.refused", self.days(days))
        }
    }

    /// A catalog entry's words with the values in it.
    static func words(_ key: String.LocalizationValue, _ values: String...) -> String {
        String(format: String(localized: key), arguments: values)
    }
}
