import Foundation
import Observation

/// The day picker, G04 (`docs/plans/ios-b2-choose-days.md` section 2): the viewer chooses their
/// days in one open proposal, the club's first days or a new member's days, and confirms them
/// (spec 05; FQ46, FQ48, FQ55, FQ99, FQ125 to FQ127).
///
/// It opens on the proposal Home read (`RootModel.ChoosingHome`), and what it shows is always the
/// server's last word: every choice and confirmation is a command whose answer is the proposal as
/// the viewer now sees it, and every refusal reads the schedule again. Nothing is drawn as chosen
/// or confirmed before the server says so, and no date shows that it didn't send (T49).
///
/// Each command has a key made when its action starts (T19). While the server may have carried a
/// command out (no answer, a busy server, an answer this build couldn't read), it stays
/// outstanding with its key, and the next action, whatever it is, settles it first, so no
/// contradictory write is sent (handoff 12: "reconcile the outstanding command first"): a choice is
/// sent again with its key; a confirmation, which can't be undone (FQ57), is sent again only for
/// Confirm itself, and for anything else the schedule is read, which says whether it went through.
/// A refusal carried nothing out, so the next action is a new one with a new key.
///
/// Nothing here counts anyone: a name on a day only where the contract gives that viewer one
/// (`owner`, `holders` to those who hold it, `held_by` to a member still choosing), and nothing
/// says who hasn't confirmed or how many have (T15, T33). An answer counts only while `current`
/// says the session and the selected club it was asked for go on, and the picker hasn't closed.
@MainActor @Observable public final class DayPickerModel {
    /// Why an action failed, which picks the line's second sentence: the network's ("Check your
    /// connection and try again.") or any other's ("Try again.").
    public enum Failure: Sendable, Equatable {
        case network
        case other
    }

    /// The line under the instructions, said once to VoiceOver as it shows (`lines`).
    public enum Line: Sendable, Equatable {
        /// A choice refused because the day is now another member's confirmed day: "Couldn’t
        /// choose {weekday}. {weekday} is now {name}’s day. Your other choices are unchanged."
        /// (`handoff12.calendar.taken`, G04-day-taken). Nil when the server named no owner.
        case chooseTaken(Weekday, owner: String?)
        /// A choice that got no answer, or was refused for another reason: the lane's placeholder
        /// in the delivered failure lines' form (the needs list's item 93).
        case chooseFailed(Weekday, Failure)
        /// A confirmation refused because one of its days is now another member's confirmed day
        /// (`handoff3.G04.error.confirmTaken`).
        case confirmTaken(Weekday, owner: String?)
        /// A confirmation refused because one of its days became contested a moment earlier:
        /// "Couldn’t confirm {weekday}. This day is contested. Your choice is kept."
        /// (`handoff6.calendar.contested.refused`, G04-confirm-refused).
        case confirmContested(Weekday)
        /// A confirmation refused because the proposed week moved on (`handoff3.G04.error.revision`).
        case weekChanged
        /// A confirmation that got no answer (`handoff12.calendar.confirm.network`,
        /// G04-confirm-failed) or failed for another reason (`.refused`).
        case confirmFailed([Weekday], Failure)
    }

    /// What is out, if anything: nothing more can be sent meanwhile.
    public enum Busy: Sendable, Equatable {
        /// A choice for this weekday's tap.
        case choosing(Weekday)
        /// A confirmation of these days: "Confirming…" (`handoff12.calendar.confirm.busy`).
        case confirming([Weekday])
        /// The schedule read again after a refusal.
        case reading
    }

    public enum Phase: Sendable, Equatable {
        /// The picker: choose, then confirm.
        case choosing
        /// The viewer has just confirmed: the receipt (G04-confirmed, -many, -others).
        case receipt
        /// Opened on a proposal the viewer had already confirmed, or one a read found confirmed
        /// (another device): the picker read-only (G04-own-confirmed).
        case reopened
        /// The proposal ended or isn't the viewer's any more, the club answered not found, or the
        /// session ended: the screen closes, and Home reads again.
        case closed
    }

    /// One weekday as the viewer sees it, from its slot alone.
    public struct Row: Sendable, Equatable, Identifiable {
        public enum Kind: Sendable, Equatable {
            /// The viewer holds it and nobody else does, still choosing: "{name} · You", "Your
            /// choice".
            case own
            /// The viewer's confirmed day.
            case ownConfirmed
            /// Another member's confirmed day, with its owner where the server names one.
            case taken(owner: Person?)
            /// Nobody has confirmed it and one other member holds it (`held_by`): their name and
            /// the Proposed tag (handoff 12's check, section 5).
            case heldBy(Person)
            /// Nobody holds it but perhaps the viewer once: "Available", and "Proposed for you"
            /// when it was proposed for the viewer (`suggested`, FQ48).
            case available(suggested: Bool)
            /// The viewer holds it with others: everyone holding it, the viewer included, in
            /// roster order (FQ46).
            case contested(holders: [Person])
            /// Two or more others hold it: "Contested", "No reveal scheduled", no names (FQ46).
            case contestedOther
        }

        public let weekday: Weekday
        public let kind: Kind
        /// The viewer holds it: the selected circle while choosing.
        public let isSelected: Bool
        /// It's a control the viewer can use now: a day they hold, or one they can choose. Taken
        /// days never are, nor anything once confirmed; with two days each and two held, the
        /// others aren't until one is removed.
        public let isEnabled: Bool
        /// It was proposed for the viewer (`suggested`).
        public let suggested: Bool

        public var id: Weekday { weekday }
    }

    /// A confirmed day's first date, as the server sent it (FQ79, FQ130).
    public struct FirstDate: Sendable, Equatable {
        public let weekday: Weekday
        public let date: LocalDate
    }

    public let club: ClubRef
    /// The viewer's own name, for "{name} · You" on a day they hold alone (a `yours` slot names
    /// nobody).
    public let viewerName: String
    public private(set) var proposal: ScheduleProposal
    public private(set) var phase: Phase
    public private(set) var busy: Busy?
    public private(set) var line: Line?
    /// How many lines have shown: the screen says each new one once, as it shows.
    public private(set) var lines = 0
    /// How many answers have changed the proposal or ended the picking: once the picker has left,
    /// Home, which keeps the proposal it read, reads again for each (`RootModel.ChoosingHome`).
    public private(set) var changes = 0

    let service: any CalendarService
    let makeKey: @Sendable () -> IdempotencyKey
    let current: @MainActor () -> Bool
    let signedOut: @MainActor () async -> Void

    private enum Command: Equatable {
        /// A tap on `tapped`, holding `holding` from then on.
        case choose(holding: [Weekday], tapped: Weekday)
        case confirm([Weekday])
    }

    private struct Outstanding {
        let command: Command
        let proposalID: String
        let version: Int
        let key: IdempotencyKey
    }

    /// The command the server may have carried out, with its key, until it's settled.
    private var outstanding: Outstanding?

    /// Nothing is out and no command waits to be settled: a picker opened again needn't be this
    /// one (`RootModel.dayPicker()`).
    public var isSettled: Bool { busy == nil && outstanding == nil }

    public init(
        club: ClubRef, viewerName: String, proposal: ScheduleProposal,
        service: any CalendarService,
        makeKey: @escaping @Sendable () -> IdempotencyKey = { IdempotencyKey.make() },
        current: @escaping @MainActor () -> Bool = { true },
        signedOut: @escaping @MainActor () async -> Void = {}
    ) {
        self.club = club
        self.viewerName = viewerName
        self.proposal = proposal
        phase =
            proposal.state != .open
            ? .closed : proposal.myState == .confirmed ? .reopened : .choosing
        self.service = service
        self.makeKey = makeKey
        self.current = current
        self.signedOut = signedOut
    }

    // MARK: What shows

    /// What the screen draws now, from the proposal last answered and where the picker stands.
    public var shown: Shown { Shown(proposal: proposal, phase: phase, busy: busy, line: line) }

    /// Monday to Saturday, from the proposal's slots; Sunday's Revisit row is the screen's own.
    public var rows: [Row] { shown.rows }

    /// The viewer's days that others hold too (`Shown.contested`).
    public var contested: [Weekday] { shown.contested }

    /// Confirm is available (`Shown.canConfirm`).
    public var canConfirm: Bool { shown.canConfirm }

    /// The receipt's start lines (`Shown.firstDates`).
    public var firstDates: [FirstDate]? { shown.firstDates }

    /// What the picker shows at a moment, from the proposal as last answered alone: its rows,
    /// Confirm's availability and the receipt's dates, with what is out and the line. The screen
    /// draws from it, and its snapshot tests make one for each state.
    public struct Shown: Sendable, Equatable {
        public let proposal: ScheduleProposal
        public let phase: Phase
        public let busy: Busy?
        public let line: Line?

        public init(proposal: ScheduleProposal, phase: Phase, busy: Busy? = nil, line: Line? = nil)
        {
            self.proposal = proposal
            self.phase = phase
            self.busy = busy
            self.line = line
        }

        /// Monday to Saturday, from the proposal's slots; Sunday's Revisit row is the screen's
        /// own.
        public var rows: [Row] {
            proposal.slots.map { slot in
                let held = slot.state == .yours || slot.state == .clash
                return Row(
                    weekday: slot.weekday, kind: kind(of: slot), isSelected: held,
                    isEnabled: phase == .choosing
                        && (held || (slot.state != .taken && !isFull)),
                    suggested: slot.suggested)
            }
        }

        /// The viewer's days that others hold too: none can be confirmed until all but one
        /// holder has chosen another day (FQ55).
        public var contested: [Weekday] {
            proposal.slots.filter { $0.state == .clash }.map(\.weekday)
        }

        /// Confirm is available: still choosing, holding exactly `days_per_member` days, none of
        /// them contested (FQ55, FQ99). It stays shown, unavailable, otherwise.
        public var canConfirm: Bool {
            phase == .choosing && proposal.myDays.count == proposal.daysPerMember
                && contested.isEmpty
        }

        /// The receipt's start lines, Monday first: each confirmed day with its first date as the
        /// server sent it (`handoff12.calendar.confirmed.start`). Nil, for "Confirmed days will
        /// go ahead.", when a day of the week is contested or a confirmed day came with no date:
        /// the app never works one out (T49).
        public var firstDates: [FirstDate]? {
            guard
                !proposal.slots.contains(where: { $0.state == .noReveal || $0.state == .clash })
            else { return nil }
            var dates: [FirstDate] = []
            for day in proposal.myDays {
                guard let slot = proposal.slots.first(where: { $0.weekday == day }),
                    slot.state == .yours, let date = slot.firstDate
                else { return nil }
                dates.append(FirstDate(weekday: day, date: date))
            }
            return dates.isEmpty ? nil : dates
        }

        private var isFull: Bool {
            proposal.daysPerMember > 1 && proposal.myDays.count >= proposal.daysPerMember
        }

        private func kind(of slot: ScheduleSlot) -> Row.Kind {
            switch slot.state {
            case .yours: proposal.myState == .confirmed ? .ownConfirmed : .own
            case .taken: .taken(owner: slot.owner)
            case .available:
                if let holder = slot.heldBy {
                    .heldBy(holder)
                } else {
                    .available(suggested: slot.suggested)
                }
            case .clash: .contested(holders: slot.holders)
            case .noReveal: .contestedOther
            }
        }
    }

    /// The days held after a tap on `weekday`, or nil when the tap sends nothing: a taken day,
    /// the viewer's own day with one day each (it stays their choice), another day while two of
    /// two are held, a tap that changes nothing.
    private func holding(afterTapping weekday: Weekday, in proposal: ScheduleProposal)
        -> [Weekday]?
    {
        guard let slot = proposal.slots.first(where: { $0.weekday == weekday }),
            slot.state != .taken
        else { return nil }
        let held = proposal.myDays
        if held.contains(weekday) {
            guard proposal.daysPerMember > 1 else { return nil }
            return held.filter { $0 != weekday }
        }
        if proposal.daysPerMember == 1 { return [weekday] }
        guard held.count < proposal.daysPerMember else { return nil }
        return (held + [weekday]).sorted()
    }

    // MARK: Actions

    /// A tap on a weekday's row: a choice holding the days it leaves held (section 2).
    public func choose(_ weekday: Weekday) async {
        guard phase == .choosing, busy == nil,
            let held = holding(afterTapping: weekday, in: proposal)
        else { return }
        await run(.choose(holding: held, tapped: weekday))
    }

    /// Confirm: exactly the days held, so a confirmation never names a day the viewer didn't see.
    public func confirm() async {
        guard busy == nil, canConfirm else { return }
        await run(.confirm(proposal.myDays))
    }

    private func run(_ asked: Command) async {
        defer { busy = nil }
        var command = asked
        // The week the action was asked on: a choice or a confirmation never moves its
        // `version`, a new revision of it does (T33).
        let shown = (id: proposal.id, version: proposal.version)
        if let kept = outstanding {
            // Settle the command the server may have carried out first. `busy` names what is out,
            // set before anything is awaited, so nothing else can be sent meanwhile.
            if case .confirm = kept.command, kept.command != asked {
                // A confirmation is never sent again for another action: the schedule says
                // whether it went through.
                guard await settle(byReading: kept) else { return }
            } else {
                busy = Self.busy(kept.command)
                guard
                    await send(kept.command, key: kept.key, to: kept.proposalID, at: kept.version)
                else { return }
                // That was the action asked for (the same tap again, or Confirm again).
                guard kept.command != asked else { return }
            }
            // Otherwise the new action follows only while it's still what was on screen.
            guard let next = following(asked, on: shown) else { return }
            command = next
        }
        busy = Self.busy(command)
        _ = await send(command, key: makeKey(), to: proposal.id, at: proposal.version)
    }

    private static func busy(_ command: Command) -> Busy {
        switch command {
        case .choose(_, let tapped): .choosing(tapped)
        case .confirm(let days): .confirming(days)
        }
    }

    /// A kept confirmation, settled by reading the schedule: true when the viewer is still
    /// choosing, so it hadn't gone through when the server answered, and its key goes. Should it
    /// still land after the read, a later choice is refused (`NOT_ALLOWED` once the viewer has
    /// confirmed) and its read reopens the picker; a later Confirm names exactly the days held,
    /// so it can't contradict it. Confirmed: the picker reopened, as on any read that finds it
    /// so. A failed read keeps the confirmation, its key and its line, and the action asked for
    /// sends nothing.
    private func settle(byReading kept: Outstanding) async -> Bool {
        busy = .reading
        let answer: Result<ClubSchedule, APIFailure>
        do {
            answer = .success(try await service.clubSchedule(of: club.id))
        } catch {
            answer = .failure(error)
        }
        guard current(), phase == .choosing, !Task.isCancelled || answer != .failure(.network)
        else { return false }
        switch answer {
        case .success(let schedule):
            outstanding = nil
            guard let fresh = schedule.proposal, fresh.state == .open else {
                close()
                return false
            }
            proposal = fresh
            line = nil
            changes += 1
            guard fresh.myState == .choosing else {
                phase = .reopened
                return false
            }
            return true
        case .failure(.notFound):
            outstanding = nil
            close()
        case .failure(.signedOut):
            outstanding = nil
            close()
            await signedOut()
        case .failure(let failure):
            show(failed(kept.command, failure == .network ? .network : .other))
        }
        return false
    }

    /// The action `asked` as it stands after an outstanding command settled, only on the week
    /// it was asked on (`shown`): the tap, on what the answer holds, while it still adds or
    /// removes the tapped day as it would have (held or not as it showed); Confirm, only while
    /// the days it named are still the days held.
    private func following(_ asked: Command, on shown: (id: String, version: Int)) -> Command? {
        guard phase == .choosing, proposal.id == shown.id, proposal.version == shown.version
        else { return nil }
        switch asked {
        case .choose(let held, let tapped):
            guard proposal.myDays.contains(tapped) != held.contains(tapped) else { return nil }
            return holding(afterTapping: tapped, in: proposal).map {
                .choose(holding: $0, tapped: tapped)
            }
        case .confirm(let days):
            guard days == proposal.myDays, canConfirm else { return nil }
            return .confirm(days)
        }
    }

    /// Sends `command` and settles its answer; true when the server carried it out.
    private func send(
        _ command: Command, key: IdempotencyKey, to proposalID: String, at version: Int
    )
        async -> Bool
    {
        outstanding = Outstanding(
            command: command, proposalID: proposalID, version: version, key: key)
        let answer: Result<ScheduleProposal, APIFailure>
        do {
            switch command {
            case .choose(let held, _):
                answer = .success(
                    try await service.choose(
                        held, in: proposalID, expectedVersion: version, key: key))
            case .confirm(let days):
                answer = .success(
                    try await service.confirm(
                        days, in: proposalID, expectedVersion: version, key: key))
            }
        } catch {
            answer = .failure(error)
        }
        // A cancelled task's call fails as the network would: that says nothing of the server.
        guard current(), phase == .choosing, !Task.isCancelled || answer != .failure(.network)
        else { return false }
        switch answer {
        case .success(let answered):
            outstanding = nil
            proposal = answered
            line = nil
            changes += 1
            switch command {
            case .choose:
                // A choice is answered on an open proposal; one that ended is nothing to choose in.
                if answered.state != .open { close() }
            case .confirm:
                // `TadayoAPIClient` reads only an answer holding the viewer confirmed.
                phase = .receipt
            }
            return true
        case .failure(.network):
            show(failed(command, .network))
            return false
        case .failure(.unavailable), .failure(.unreadable):
            // The server may have carried it out: the key stays with it.
            show(failed(command, .other))
            return false
        case .failure(.signedOut):
            outstanding = nil
            close()
            await signedOut()
            return false
        case .failure(let refusal):
            outstanding = nil
            await readAgain(after: command, refusal)
            return false
        }
    }

    /// After a refusal: the schedule read again, its proposal shown as the truth, with the
    /// refusal's line when it says why.
    private func readAgain(after command: Command, _ refusal: APIFailure) async {
        busy = .reading
        let answer: Result<ClubSchedule, APIFailure>
        do {
            answer = .success(try await service.clubSchedule(of: club.id))
        } catch {
            answer = .failure(error)
        }
        guard current(), phase == .choosing, !Task.isCancelled || answer != .failure(.network)
        else { return }
        switch answer {
        case .success(let schedule):
            guard let fresh = schedule.proposal, fresh.state == .open else {
                close()
                return
            }
            proposal = fresh
            changes += 1
            guard fresh.myState == .choosing else {
                // Confirmed meanwhile, on another device.
                line = nil
                phase = .reopened
                return
            }
            if let refused = Self.refused(command, refusal, now: fresh) {
                show(refused)
            } else {
                line = nil
            }
        case .failure(.notFound):
            // The club may be gone: Home reads again, and its own chain says so (#165).
            close()
        case .failure(.signedOut):
            close()
            await signedOut()
        case .failure(let failure):
            show(failed(command, failure == .network ? .network : .other))
        }
    }

    private func failed(_ command: Command, _ failure: Failure) -> Line {
        switch command {
        case .choose(_, let tapped): .chooseFailed(tapped, failure)
        case .confirm(let days): .confirmFailed(days, failure)
        }
    }

    /// What a refusal says once the schedule is read again: why, where the read shows it, or
    /// nothing for a choice the week moved on from (the new week shows).
    private static func refused(_ command: Command, _ refusal: APIFailure, now: ScheduleProposal)
        -> Line?
    {
        func slot(_ day: Weekday) -> ScheduleSlot? { now.slots.first { $0.weekday == day } }
        switch command {
        case .choose(_, let tapped):
            switch refusal {
            case .notAllowed:
                if let taken = slot(tapped), taken.state == .taken {
                    return .chooseTaken(tapped, owner: taken.owner?.displayName)
                }
                return .chooseFailed(tapped, .other)
            case .versionConflict, .membershipChanged, .notFound:
                return nil
            default:
                return .chooseFailed(tapped, .other)
            }
        case .confirm(let days):
            switch refusal {
            case .notAllowed:
                if let day = days.first(where: { slot($0)?.state == .taken }) {
                    return .confirmTaken(day, owner: slot(day)?.owner?.displayName)
                }
                if let day = days.first(where: { slot($0)?.state == .clash }) {
                    return .confirmContested(day)
                }
                return .confirmFailed(days, .other)
            case .versionConflict, .membershipChanged, .notFound:
                return .weekChanged
            default:
                return .confirmFailed(days, .other)
            }
        }
    }

    private func close() {
        phase = .closed
        line = nil
        changes += 1
    }

    private func show(_ shown: Line) {
        line = shown
        lines += 1
    }
}
