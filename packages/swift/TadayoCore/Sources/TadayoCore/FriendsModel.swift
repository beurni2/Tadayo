import Foundation
import Observation

/// Friends for an active or paused club as `F01-friends` and its variants show it
/// (`docs/plans/ios-b2-friends.md` section 2), made from one `listMembers` answer, the club's state
/// in the list and the phone's zone, so the screen and its snapshot tests draw any state from it.
///
/// The rows are the server's, in its `position` order and never sorted by date (spec 09; FQ26,
/// FQ98): Next up stays where its member is. A row's date is the member's `next_day` as the
/// server sent it, and nothing else: a member with none has no date, no target and no Next up,
/// and nothing says why (T15, T49). Nothing counts anyone or names who hasn't confirmed (T33).
public struct FriendsShown: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public let person: Person
        /// The viewer's own row: "Ben · You".
        public let isViewer: Bool
        /// The member's next day to open (`next_day`), which the row opens by its id (T4); nil
        /// while they have none.
        public let next: Occurrence?
        /// The server's Next up, on a member whose day the row shows.
        public let nextUp: Bool
        /// Whether the row's visible dates show their year (`VisibleYear`, by the server's
        /// time); spoken ones always do.
        public let includingYear: Bool

        public var id: String { person.membershipID }
    }

    public let club: ClubRef
    public let clubZone: TimeZone
    public let deviceZone: TimeZone
    /// The server's time when it answered, which decides whether a visible date shows its year
    /// (`VisibleYear`; T1).
    public let serverNow: Date
    public let rows: [Row]
    /// A paused club: "New days are paused." in the subtitle's place (handoff 12's frame 13;
    /// FQ16).
    public let paused: Bool

    public init(_ members: MemberList, state: ClubState, deviceZone: TimeZone) {
        let club = members.club
        self.club = club
        clubZone = TimeZone(identifier: club.timezone) ?? .gmt
        self.deviceZone = deviceZone
        serverNow = members.serverClock.serverNow
        paused = state == .paused
        let zone = clubZone
        let now = serverNow
        rows = members.members
            .enumerated()
            .sorted { ($0.element.position, $0.offset) < ($1.element.position, $1.offset) }
            .map(\.element)
            .map { member in
                let next = member.nextDay
                return Row(
                    person: member.person,
                    isViewer: member.person.membershipID == club.myMembershipID, next: next,
                    nextUp: member.nextUp && next != nil,
                    includingYear: next.map {
                        VisibleYear.needed(
                            for: $0.localDate, opensAt: $0.revealAt, serverNow: now,
                            clubZone: zone, device: deviceZone)
                    } ?? false)
            }
    }
}

/// A member's next day as a Friends row writes it (`docs/plans/ios-b2-friends.md` section 2,
/// readings 1 and 2): at home, one line, the club's date and its opening (handoff 5's
/// `friends.date`, which handoff 12's copy replacements name for every F01 date line); away from
/// the club's zone, the phone's date, opening and zone first (handoff 12: "When travelling, local
/// time comes first on Home, Friends, Add/F02"), then the club's opening and zone, with the club's
/// date only when the two dates differ (handoff 5's `friends.date.travelling` and `.club`, handoff
/// 6's `.club.dated`). Every time is the server's `reveal_at`, formatted in each zone on its own
/// (T1, T2); the zones are compared by their IANA identifiers, never their offsets
/// (`LocalOpening`). A visible date shows its year where the row says
/// (`FriendsShown.Row.includingYear`); a spoken one always does (FQ44).
public struct FriendDates: Sendable, Equatable {
    /// The opening where the phone is.
    public struct Local: Sendable, Equatable {
        public let date: String
        public let time: String
        public let zoneName: String
        /// The local date and opening with the year, as VoiceOver says it before the club's.
        public let spokenDateTime: String
    }

    /// Nil when the phone is in the club's zone.
    public let local: Local?
    /// The club's date: at home always; away only when it isn't the phone's date.
    public let clubDate: String?
    public let clubTime: String
    public let clubZoneName: String
    /// The club's date with its year, as VoiceOver says it.
    public let clubSpokenDate: String
    /// The club's date and opening with the year, as VoiceOver says it after the phone's.
    public let clubSpokenDateTime: String

    /// The lines for `date` opening at `opensAt`, the year shown on both or neither.
    public init(
        date: LocalDate, opensAt: Date, clubZone: TimeZone, deviceZone: TimeZone,
        includingYear: Bool, labels: DateLabels
    ) {
        let away = LocalOpening(
            opensAt: opensAt, clubDate: date, clubZone: clubZone, device: deviceZone)
        local = away.map {
            Local(
                date: labels.fullDate(of: opensAt, in: $0.zone, includingYear: includingYear),
                time: labels.time(opensAt, in: $0.zone), zoneName: labels.zoneName($0.zone),
                spokenDateTime: labels.fullDateTime(opensAt, in: $0.zone))
        }
        clubDate =
            (away?.datesDiffer ?? true)
            ? labels.fullDate(date, includingYear: includingYear) : nil
        clubTime = labels.time(opensAt, in: clubZone)
        clubZoneName = labels.zoneName(clubZone)
        clubSpokenDate = labels.fullDate(date, includingYear: true)
        clubSpokenDateTime = labels.fullDateTime(opensAt, in: clubZone)
    }
}

/// Friends' roster for one club (`docs/plans/ios-b2-friends.md` section 2).
/// `RootModel.friends(deviceZone:)` makes one for the selected club.
///
/// One read, `GET /v1/clubs/{club_id}/members`, as the tab shows and on its Retry, and quietly
/// again whenever the tab shows a loaded roster again (`refresh()`). An answer counts only while
/// `current` says so (the session it was asked in hasn't ended and the club is still the selected
/// one), while the read wasn't cancelled, and only for the latest read. A not found means the club
/// is no longer the caller's to read (T9, T14): the model is `closed`, and `gone` has the list
/// read again, which decides. A `signedOut` answer ends the session. Nothing is written anywhere.
@MainActor @Observable public final class FriendsModel {
    public typealias Failure = ClubDetailsModel.Failure

    public enum Roster: Sendable, Equatable {
        case loading
        case loaded(FriendsShown)
        case failed(Failure)
    }

    /// The club as the list had it when the model was made: its state says whether new days are
    /// paused.
    public let club: ClubSummary
    /// The phone's zone, in which a travelling row reads its opening first.
    public let deviceZone: TimeZone
    public private(set) var roster = Roster.loading
    /// A read answered not found: nothing of the club stays on screen (T9).
    public private(set) var closed = false

    let clubs: any ClubService
    let current: @MainActor () -> Bool
    let gone: @MainActor () async -> Void
    let signedOut: @MainActor () async -> Void
    /// Each roster read that answered while current, as the server sent it: the app keeps it as
    /// the share extension's roster cache (`docs/plans/ios-b2-spike-share.md` section 0.5).
    let read: @MainActor (MemberList) -> Void
    private var reads = 0
    /// Made once the list, read again for a not found, still held the club, and no read has
    /// answered since: a not found then fails rather than reading the list again, as Home does
    /// when relisting (`RootModel.loadHome(relisting:)`), so the two can't take turns for ever.
    private var relisting: Bool

    public init(
        club: ClubSummary, clubs: any ClubService, deviceZone: TimeZone = .autoupdatingCurrent,
        current: @escaping @MainActor () -> Bool = { true }, relisting: Bool = false,
        gone: @escaping @MainActor () async -> Void = {},
        signedOut: @escaping @MainActor () async -> Void = {},
        read: @escaping @MainActor (MemberList) -> Void = { _ in }
    ) {
        self.read = read
        self.relisting = relisting
        self.club = club
        self.clubs = clubs
        self.deviceZone = deviceZone
        self.current = current
        self.gone = gone
        self.signedOut = signedOut
    }

    /// The roster, when the tab shows and on its Retry.
    public func load() async {
        await read(quiet: false)
    }

    /// The roster read again as the tab shows again: what's shown stays while the read is out,
    /// and stays if it fails (a not found still closes it, and a session ended still ends it). A
    /// roster never read loads as on Retry; a failure stays until its Retry, as a failed Home does
    /// (`RootModel.refreshHome`).
    public func refresh() async {
        switch roster {
        case .loaded: await read(quiet: true)
        case .loading: await read(quiet: false)
        case .failed: return
        }
    }

    private func read(quiet: Bool) async {
        reads += 1
        let asked = reads
        if !quiet { roster = .loading }
        let answer: Result<MemberList, APIFailure>
        do {
            answer = .success(try await clubs.members(of: club.id))
        } catch {
            answer = .failure(error)
        }
        guard !Task.isCancelled, current(), asked == reads else { return }
        switch answer {
        case .success(let members):
            relisting = false
            roster = .loaded(FriendsShown(members, state: club.state, deviceZone: deviceZone))
            read(members)
        case .failure(let failure):
            if let failed = await settle(failure), !quiet { roster = .failed(failed) }
        }
    }

    /// What a failed read leads to, as the club's week has it: the model closed and the list read
    /// again for a club no longer the caller's, the session ended for a `signedOut` answer
    /// (neither shows a failure), or the failure the tab shows; a not found while `relisting`,
    /// the refused form.
    private func settle(_ failure: APIFailure) async -> Failure? {
        switch failure {
        case .notFound where relisting:
            return .refused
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
}
