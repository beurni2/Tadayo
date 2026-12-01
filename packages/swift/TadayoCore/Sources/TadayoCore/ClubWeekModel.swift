import Foundation
import Observation

/// The club's week as `G05-schedule` and `G05-schedule-choose-own` show it
/// (`docs/plans/ios-b2-club-week.md` section 2), made from one `getSchedule` answer and the club's
/// state alone, so the screen and its snapshot tests draw any state from it.
///
/// Its names are `current`'s, the week in force today as the server gives it to this viewer (spec
/// 05; FQ100, FQ124): a weekday with a member names that member, and any other reads "No reveal
/// scheduled" with no name (handoff 6's `weekRows.unconfirmed` and `.unused`). The open proposal
/// that includes the viewer adds only three things: a day nobody holds in `current` that it says
/// is contested reads "Contested", with no names or count (`weekRows.contested`; FQ46); the
/// viewer's "Choose your day" while they choose (handoff 5's `firstDays.personalDiscovery`); and,
/// once they have confirmed, their own rows open the reopened picker (handoff 12's
/// `ownConfirmedRoute`). No next date, no Next up and no signal of anything added
/// (`weekRows.nextDates`, `.nextUp`, `.contentSignals`: false), and nothing that counts anyone or
/// says who hasn't confirmed (T15, T33).
public struct ClubWeekShown: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public enum Kind: Sendable, Equatable {
            /// A member's day in force: their name, "{name} · You" for the viewer.
            case member(Person, isViewer: Bool)
            /// Nobody's day in force, and contested in the open proposal: "Contested" over "No
            /// reveal scheduled", with no names.
            case contested
            /// Nobody's day: "No reveal scheduled".
            case empty
        }

        public let weekday: Weekday
        public let kind: Kind
        /// The viewer's own day while the open proposal says they have confirmed it (`my_state`
        /// `confirmed`, the weekday among `my_days`): the row opens the reopened picker
        /// (`G04-own-confirmed`), which shows those days. A day of theirs in force that the
        /// proposal doesn't hold (a restarted club's earlier week: FQ124), and every other row,
        /// is read-only.
        public let opensPicker: Bool

        public var id: Weekday { weekday }
    }

    /// "Choose your day", or "Choose your days" with two days each.
    public enum ChooseOwn: Sendable, Equatable {
        case one
        case many
    }

    public let club: ClubRef
    /// Monday to Saturday; Sunday's Revisit row is the screen's own (T6).
    public let rows: [Row]
    /// The viewer's "Choose your day" row, while the open proposal says they still choose.
    public let chooseOwn: ChooseOwn?
    /// A paused club: "New days are paused." (handoff 3's `G05.schedule.paused`; FQ16).
    public let paused: Bool
    /// The open proposal that includes the viewer, which the picker opens on; nil when none is
    /// open.
    public let proposal: ScheduleProposal?

    public init(_ schedule: ClubSchedule, state: ClubState) {
        let club = schedule.week.club
        let open = schedule.proposal.flatMap { $0.state == .open ? $0 : nil }
        let confirmed = open?.myState == .confirmed
        self.club = club
        proposal = open
        paused = state == .paused
        chooseOwn =
            open?.myState == .choosing ? ((open?.daysPerMember ?? 1) > 1 ? .many : .one) : nil
        rows = Weekday.allCases.map { day in
            if let person = schedule.week.assignments.first(where: { $0.weekday == day })?.person {
                let isViewer = person.membershipID == club.myMembershipID
                return Row(
                    weekday: day, kind: .member(person, isViewer: isViewer),
                    opensPicker: isViewer && confirmed && open?.myDays.contains(day) == true)
            }
            let slot = open?.slots.first { $0.weekday == day }
            let contested = slot?.state == .clash || slot?.state == .noReveal
            return Row(weekday: day, kind: contested ? .contested : .empty, opensPicker: false)
        }
    }
}

/// The local-times sheet as `G05-local-times` and `G05-local-times-same-zone` show it
/// (`docs/plans/ios-b2-club-week.md` section 2), made from one `listMembers` answer, the open day
/// in one `getClub` answer and the phone's zone.
///
/// The open day comes first, if one is open (handoff 6's `openFirst`), then each other member's
/// next day (`Member.next_day`), in time order: one block per member, and none for the open day's
/// member's next day (FQ83). A member with no next day has no block, and nothing says why (T15,
/// T49). Every time is the server's `reveal_at` or `close_at`, formatted in each zone on its own
/// (handoff 6's `zoneSource`, T1); whether the phone is in the club's zone is decided by the zones'
/// IANA identifiers, never their offsets (`selection`).
public struct LocalTimes: Sendable, Equatable {
    public struct Block: Sendable, Equatable, Identifiable {
        public let occurrence: Occurrence
        /// The viewer's own day: "Your {weekday}".
        public let isViewer: Bool
        /// The day open now: first, with "Open now".
        public let isOpen: Bool

        public var id: String { occurrence.id }
    }

    public let club: ClubRef
    public let clubZone: TimeZone
    public let deviceZone: TimeZone
    public let blocks: [Block]

    /// The phone is in the club's zone: one "Club and your time" for each block.
    public var sameZone: Bool { clubZone.identifier == deviceZone.identifier }

    public init(members: MemberList, openDay: Occurrence?, deviceZone: TimeZone) {
        let club = members.club
        self.club = club
        clubZone = TimeZone(identifier: club.timezone) ?? .gmt
        self.deviceZone = deviceZone
        let viewer = club.myMembershipID
        let openStar = openDay?.star.membershipID
        let next = members.members
            .sorted { $0.position < $1.position }
            .filter { $0.person.membershipID != openStar }
            .compactMap(\.nextDay)
            .filter { $0.id != openDay?.id }
        // A stable sort: the roster's order between two days opening at the same instant.
        let ordered = next.enumerated()
            .sorted { ($0.element.revealAt, $0.offset) < ($1.element.revealAt, $1.offset) }
            .map(\.element)
        let open = openDay.map {
            Block(occurrence: $0, isViewer: $0.star.membershipID == viewer, isOpen: true)
        }
        blocks =
            (open.map { [$0] } ?? [])
            + ordered.map {
                Block(occurrence: $0, isViewer: $0.star.membershipID == viewer, isOpen: false)
            }
    }
}

/// One block's opening and closing in one zone, in the phone's own form (FQ44), each date with its
/// year (handoff 12's `timeAndYear.fullYearAlways`): the date and time each line shows, and the
/// full date and time VoiceOver says.
public struct ZoneTimes: Sendable, Equatable {
    public let zoneName: String
    public let opensDate: String
    public let opensTime: String
    public let closesDate: String
    public let closesTime: String
    public let opensSpoken: String
    public let closesSpoken: String
}

extension LocalTimes.Block {
    /// The block's opening and closing in `zone`: each the instant's own date and time there, so
    /// across a date line the two zones' dates differ.
    public func times(in zone: TimeZone, labels: DateLabels) -> ZoneTimes {
        let opens = occurrence.revealAt
        let closes = occurrence.closeAt
        return ZoneTimes(
            zoneName: labels.zoneName(zone),
            opensDate: labels.fullDate(of: opens, in: zone, includingYear: true),
            opensTime: labels.time(opens, in: zone),
            closesDate: labels.fullDate(of: closes, in: zone, includingYear: true),
            closesTime: labels.time(closes, in: zone),
            opensSpoken: labels.fullDateTime(opens, in: zone),
            closesSpoken: labels.fullDateTime(closes, in: zone))
    }
}

/// The club's week and its local times, for one club (`docs/plans/ios-b2-club-week.md` section
/// 2). `RootModel.clubWeek(_:)` makes one for the selected club.
///
/// Two reads, each with its own state, as Club details and Members have (`ClubDetailsModel`): the
/// week, from `GET /v1/clubs/{club_id}/schedule` whole; and the local times, from
/// `GET /v1/clubs/{club_id}/members` and `GET /v1/clubs/{club_id}` together, each time the sheet
/// opens. An answer counts only while `current` says so (the session it was asked in hasn't ended
/// and the club is still the selected one), while the read wasn't cancelled, and only for the
/// latest read of its kind. A not found means the club is no longer the caller's to read (T9,
/// T14): the model is `closed`, which closes the screens showing it, and `gone` has the list read
/// again, which decides. A `signedOut` answer ends the session. Nothing is written anywhere.
@MainActor @Observable public final class ClubWeekModel {
    public typealias Failure = ClubDetailsModel.Failure

    public enum Week: Sendable, Equatable {
        case loading
        case loaded(ClubWeekShown)
        case failed(Failure)
    }

    public enum Times: Sendable, Equatable {
        case loading
        case loaded(LocalTimes)
        case failed(Failure)
    }

    /// The club as the list (or Club details, once read) had it when the model was made: its
    /// state says whether new days are paused.
    public let club: ClubSummary
    /// The phone's zone, which the local times are given in beside the club's.
    public let deviceZone: TimeZone
    public private(set) var week = Week.loading
    public private(set) var times = Times.loading
    /// A read answered not found: nothing of the club stays on screen (T9).
    public private(set) var closed = false

    let clubs: any ClubService
    let calendar: any CalendarService
    let current: @MainActor () -> Bool
    let gone: @MainActor () async -> Void
    let signedOut: @MainActor () async -> Void
    /// The club's last day picker, if any (`RootModel.dayPicker(from:)`).
    let lastPicker: @MainActor () -> DayPickerModel?
    /// The club's last picker and how many answers had changed it when the read that gave the
    /// week shown started: a picker that has changed since knows more than the week, whose
    /// proposal's `version` doesn't move on a choice or a confirmation (T33), as Home's does
    /// (`RootModel.homeSawPicker`).
    private(set) var sawPicker: (picker: DayPickerModel, changes: Int)?
    private var weekReads = 0
    private var timeReads = 0

    public init(
        club: ClubSummary, clubs: any ClubService, calendar: any CalendarService,
        deviceZone: TimeZone = .autoupdatingCurrent,
        current: @escaping @MainActor () -> Bool = { true },
        gone: @escaping @MainActor () async -> Void = {},
        signedOut: @escaping @MainActor () async -> Void = {},
        lastPicker: @escaping @MainActor () -> DayPickerModel? = { nil }
    ) {
        self.club = club
        self.clubs = clubs
        self.calendar = calendar
        self.deviceZone = deviceZone
        self.current = current
        self.gone = gone
        self.signedOut = signedOut
        self.lastPicker = lastPicker
    }

    /// The week, when it shows and on its Retry.
    public func load() async {
        await readWeek(quiet: false)
    }

    /// The week read again as it shows again after the picker: what's shown stays while the
    /// read is out, and stays if it fails (a not found still closes it, and a session ended still
    /// ends it). A week not loaded yet loads as on Retry.
    public func refresh() async {
        guard case .loaded = week else { return await readWeek(quiet: false) }
        await readWeek(quiet: true)
    }

    private func readWeek(quiet: Bool) async {
        weekReads += 1
        let asked = weekReads
        if !quiet { week = .loading }
        // What the picker had answered as this read started.
        let saw = lastPicker().map { (picker: $0, changes: $0.changes) }
        let answer = await Self.result { [calendar, club] () async throws(APIFailure) in
            try await calendar.clubSchedule(of: club.id)
        }
        guard !Task.isCancelled, current(), asked == weekReads else { return }
        switch answer {
        case .success(let schedule):
            week = .loaded(ClubWeekShown(schedule, state: club.state))
            sawPicker = saw
        case .failure(let failure):
            if let failed = await settle(failure), !quiet { week = .failed(failed) }
        }
    }

    /// The local times, each time the sheet opens and on its Retry: the members and the club's
    /// details read together, since the sheet needs both (the next days and the open day).
    public func loadTimes() async {
        timeReads += 1
        let asked = timeReads
        times = .loading
        let id = club.id
        async let list = Self.result { [clubs] () async throws(APIFailure) in
            try await clubs.members(of: id)
        }
        async let detail = Self.result { [clubs] () async throws(APIFailure) in
            try await clubs.club(id)
        }
        let answers = await (list, detail)
        guard !Task.isCancelled, current(), asked == timeReads else { return }
        switch answers {
        case (.success(let members), .success(let detail)):
            times = .loaded(
                LocalTimes(members: members, openDay: detail.club.openDay, deviceZone: deviceZone))
        case (.failure(let failure), _), (_, .failure(let failure)):
            // A session ended, then a not found, from either, decides over any other failure.
            let worst =
                ClubDetailsModel.decisive(answers.0.failure, answers.1.failure) ?? failure
            if let failed = await settle(worst) { times = .failed(failed) }
        }
    }

    /// What a failed read leads to, as Club details has it: the model closed and the list read
    /// again for a club no longer the caller's, the session ended for a `signedOut` answer
    /// (neither shows a failure), or the failure the screen shows.
    private func settle(_ failure: APIFailure) async -> Failure? {
        switch failure {
        case .notFound:
            closed = true
            await gone()
            return nil
        case .signedOut:
            await signedOut()
            return nil
        case .network:
            return .network
        default:
            return .refused
        }
    }

    private nonisolated static func result<T: Sendable>(
        _ body: @Sendable () async throws(APIFailure) -> T
    ) async -> Result<T, APIFailure> {
        do {
            return .success(try await body())
        } catch {
            return .failure(error)
        }
    }
}

extension Result {
    fileprivate var failure: Failure? {
        if case .failure(let failure) = self { return failure }
        return nil
    }
}
