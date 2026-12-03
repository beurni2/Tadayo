import Foundation
import Observation

/// Where the app opens, from the session and the account (handoff 1: "Email → code → age
/// confirmation when needed → profile when needed → … Home"). No session is sign-in; then
/// `GET /v1/me` decides: no age, A02-age; no name, A03-profile; else the tabs, where
/// `GET /v1/clubs` decides what they show: no club, or the clubs with one selected, whose Home
/// is read in turn (`home`). Nothing is assumed while a call is out or failed, and a list this
/// build can't draw is never shown as empty (T49).
@MainActor @Observable public final class RootModel {
    /// Why a read failed: "Check your connection" is said only when no answer came.
    public enum Failure: Sendable, Equatable {
        case network
        case other
    }

    public enum Route: Sendable, Equatable {
        /// The device's keychain is being read for a session: the launch screen's canvas alone,
        /// with nothing on it, until a session is found (handoff 7, FQ96's default). With none,
        /// sign-in follows at once and no wait was ever shown.
        case starting
        /// A kept session is found and its account is being read, at launch or on Retry: the
        /// canvas with the spinner and "Loading your account…" (`root.loading`).
        case reading
        /// The session is being ended on the server and here, whether the person asked (Leave
        /// sign-in, the Lab's Log out) or the server ended it: the canvas with the spinner and
        /// "Leaving sign-in…" (`root.leaving`, FQ89).
        case leaving
        /// A02-email and A02-code, in `signIn`.
        case signIn
        /// A02-age, in `profile`.
        case confirmAge
        /// A03-profile, in `profile`.
        case profile
        /// Home, Friends and Memories, showing `clubs` for `account`.
        case tabs
        /// The account couldn't be read: a launch failure with Retry, and no tabs.
        case failed(Failure)
        /// Leave sign-in ended the session but the device couldn't forget it: Retry leaves again,
        /// rather than show sign-in over a session still kept, in this launch. After a relaunch,
        /// `start()` decides from the keychain afresh.
        case leaveFailed
        /// A verified code's session couldn't be kept on the device: Retry starts again, which,
        /// with nothing kept, is sign-in, with the address that was typed still in its field.
        case signInNotKept
    }

    public enum Clubs: Sendable, Equatable {
        /// Every tab's loading state: H01-loading-no-club on Home.
        case loading
        /// G06-no-club, F01-no-club and M01-no-club, with Home's accepted invitations first when
        /// the list holds any (`acceptedInvitations`; handoff 9's `acceptedInvitations.noClub`).
        case noClub
        /// The account's clubs, one of them selected (`selectedClubID`), with any invitations it
        /// accepted (`acceptedInvitations`, which the switcher shows after the clubs).
        case listed(ClubList)
        /// Every tab's failure state, with Retry: H01-error-no-club on Home.
        case failed(Failure)
    }

    /// What Home shows for the selected club (`docs/plans/ios-b1-clubs-root.md` section 1).
    public enum Home: Sendable, Equatable {
        /// Its reads are out: H01-loading.
        case loading
        /// A club that hasn't started (`proposed`): H01-awaiting-activation, with frame 13's
        /// words when `review`, the creator's own decision on the open revision being pending
        /// (handoff 8's `creatorReviewRequired`, FQ84).
        case awaiting(review: Bool)
        /// A suspended club: H01-unavailable, with nothing of the club (T9, spec 22).
        case unavailable
        /// An open day whose page holds cards: the feed is B5's, so FQ90's words, neither empty
        /// nor a failure (`docs/plans/ios-b2-home.md` section 1).
        case notInThisBuild
        /// No day is open and one is announced: the waiting card (H01-waiting, H01-travelling,
        /// H01-travelling-dateline, H01-sunday, H01-after-close; H01-paused-own-day when the list
        /// calls the club paused, FQ50).
        case waiting(WaitingHome)
        /// A day is open and nothing has been added to it: H01-quiet, or H01-quiet-your-day on
        /// the viewer's own day.
        case quiet(QuietHome)
        /// Fewer than two members and no announced day left: H01-paused (FQ16).
        case paused
        /// Active with no confirmed day, and the caller still choosing in the open proposal:
        /// H01-confirm-days, asking for the proposal's `daysPerMember` days, with the proposal the
        /// day picker opens on (`dayPicker()`). No past day: handoff 12's `pastDayCard.scope`
        /// names no-days Home, whose frame 7 has no own choice, so where this Home would put one
        /// waits for the next brief (`docs/design/handoff-7/ios-lane-needs.md`, item 88).
        case confirmDays(ChoosingHome)
        /// Active with no day coming and nothing for the caller to choose: H01-no-days (FQ134),
        /// with its newest past day, if any (H01-no-days-past).
        case noDays(ClubDaysHome)
        /// The selected club answered not found and the list read again no longer holds it:
        /// H01-access-lost on every tab, with nothing of the club, and no other club put in its
        /// place (handoffs 5 and 6, `deniedHeader`).
        case lost
        /// Its reads failed: H01-error, with Retry.
        case failed(Failure)
    }

    /// A waiting Home (`getHome`'s `waiting`): the next day to open and the clock its countdown
    /// runs from (T1), the club and its date today (`club_today`, for Sunday's Home), and the
    /// newest past day the caller can still read something in, for the past day card
    /// (`handoff12.home.pastDayCard`), if any.
    public struct WaitingHome: Sendable, Equatable {
        public let serverClock: ServerClock
        public let club: ClubRef
        public let clubToday: LocalDate
        public let next: Occurrence
        public let pastDay: Occurrence?
        /// The list calls the club paused (`ClubSummary.state`): H01-paused-own-day, with "New
        /// days are paused." and Club details under the card's actions (FQ50).
        public let paused: Bool

        public init(
            serverClock: ServerClock, club: ClubRef, clubToday: LocalDate, next: Occurrence,
            pastDay: Occurrence?, paused: Bool
        ) {
            self.serverClock = serverClock
            self.club = club
            self.clubToday = clubToday
            self.next = next
            self.pastDay = pastDay
            self.paused = paused
        }

        /// Whether the next day is the viewer's own, by the membership the club's record names
        /// as theirs (`ClubRef.myMembershipID`): "Your Monday" and "Add to your Monday" (handoff
        /// 6's `selfName`, handoff 12's `addOwn`).
        public var isOwnDay: Bool { next.star.membershipID == club.myMembershipID }
    }

    /// No-days Home (`getHome`'s `no_days` with nothing for the caller to choose): the club, the
    /// clock its answer came with (T1), and the newest past day the caller can still read
    /// something in, for the past day card (`handoff12.home.pastDayCard.scope`, "no-days"; #164's
    /// `recent_days`), if any. No date of a day to come is ever made up (T49).
    public struct ClubDaysHome: Sendable, Equatable {
        public let serverClock: ServerClock
        public let club: ClubRef
        public let pastDay: Occurrence?

        public init(serverClock: ServerClock, club: ClubRef, pastDay: Occurrence?) {
            self.serverClock = serverClock
            self.club = club
            self.pastDay = pastDay
        }
    }

    /// H01-confirm-days: the club, and the open proposal its schedule read gave, in which the
    /// caller still chooses (`docs/plans/ios-b2-choose-days.md` section 1). The day picker opens
    /// on it at once, with no read of its own; once the picker has left, Home reads again.
    public struct ChoosingHome: Sendable, Equatable {
        public let club: ClubRef
        public let proposal: ScheduleProposal

        public init(club: ClubRef, proposal: ScheduleProposal) {
            self.club = club
            self.proposal = proposal
        }

        /// How many days Choose your day (or days) asks for.
        public var daysPerMember: Int { proposal.daysPerMember }
    }

    /// An open day with nothing added (`getHome`'s `day`, its page empty): which day, whether it
    /// is the viewer's own, the club's next day, if one is announced, for "Next:", and whether
    /// the list calls the club paused, for "New days are paused." (handoff 12's `home.pausedOwn`),
    /// as on a waiting Home.
    public struct QuietHome: Sendable, Equatable {
        public let serverClock: ServerClock
        public let club: ClubRef
        public let day: ClubHome.OpenDay
        public let next: Occurrence?
        public let paused: Bool

        public init(
            serverClock: ServerClock, club: ClubRef, day: ClubHome.OpenDay, next: Occurrence?,
            paused: Bool
        ) {
            self.serverClock = serverClock
            self.club = club
            self.day = day
            self.next = next
            self.paused = paused
        }
    }

    public private(set) var route = Route.starting
    public private(set) var clubs = Clubs.loading
    /// The invitations the account accepted that haven't become a membership, as the last read of
    /// the list gave them, in its order, each with whether this phone holds its link for the
    /// account (handoff 9's `acceptedInvitations`). None while the list loads or failed, and none
    /// once the account is left (`safeLifecycle`). Never a club: none is selected.
    public private(set) var acceptedInvitations: [AcceptedInvitation] = []
    /// The club the tabs show, while the list holds clubs: the one this account kept, if the
    /// list still holds it, and otherwise the first in the server's order. A suspended club
    /// stays selected: no other club is put in its place (handoff 5's `deniedHeader.selectedId`).
    public private(set) var selectedClubID: String?
    /// Home for the selected club, read each time a club is selected or the list comes back.
    public private(set) var home = Home.loading
    /// The complete account the tabs show (the header's initial), only while they show it:
    /// nothing of it outlives Leave sign-in (T11).
    public private(set) var account: Account?
    public private(set) var signIn: SignInModel?
    public private(set) var profile: ProfileModel?
    /// The invitation shown over the tabs, from a link opened or an accepted invitation the club
    /// list holds (`docs/plans/ios-b1-invitation.md` section 1), or nil.
    public private(set) var invitation: InvitationModel?
    /// Welcome's Create a club led here: the tabs open `G01-create` on Home as they first show
    /// (`arrivalCreate()`; handoff 8's route "A02-email, then age/profile if needed, then
    /// G01-create"). Held in memory, for the first account that shows, as a link opened before
    /// sign-in is; a newer link replaces it (`docs/plans/ios-b1-welcome.md` section 2).
    public private(set) var createsClubOnArrival = false
    /// Create a club, from the sign-in that took it until the tabs first show, in memory only:
    /// through Retry after a session the phone couldn't keep, whose new sign-in starts at
    /// A02-email with no route taken, and through a session the server ends during the age or the
    /// profile, for that account alone, as a held link is (FQ135's default). Leave sign-in and
    /// Welcome shown again forget it.
    private struct HeldCreate {
        /// The account it's for; nil until one shows.
        let accountID: String?
    }
    private var createHeld: HeldCreate?

    /// Moves each time the app leaves an account. An answer to a call made before is dropped, so
    /// nothing that lands after Leave sign-in can route back into the account left (spec 23).
    private(set) var epoch = 0
    /// The Leave sign-in under way: a second one waits for it, and nothing starts meanwhile.
    private var leaving: Task<Void, Never>?
    /// What a Leave that couldn't forget the session was ending, so its Retry ends it the same
    /// way.
    private var unfinished: Ending?
    /// Moves each time Home or the list is read: an answer to an earlier read of Home, for a
    /// club since left behind, say, is dropped.
    private var homeReads = 0
    /// Moves each time the list is read: an answer to an earlier read is dropped, so the newest
    /// read decides.
    private var listReads = 0
    /// The club Home found no longer the caller's (`H01-access-lost`), until a club is chosen (in
    /// the switcher, or by making or joining one), the list holds it again or no club at all, or
    /// the session ends: a list read again meanwhile (Retry after a failed one, an Accept the
    /// server joined after Back) shows it lost again while the list doesn't hold it, never
    /// another club in its place (handoff 6's `deniedHeader.selectedId`). Kept in memory only: a
    /// relaunch selects as B1 does
    /// (`RootModelClubsTests.aKeptClubTheListNoLongerHoldsGivesWayToTheFirst`).
    private var lostClubID: String?
    /// Home read again when the next day opens or the open one closes, by the server's clock
    /// (`scheduleHomeRead(after:asked:)`); cancelled when Home is read for any other reason.
    private(set) var homeTimer: Task<Void, Never>?
    /// The proposed rosters made in this session, by club (`proposedRoster(of:)`), forgotten with
    /// the session's clubs.
    private var proposing: (models: [String: ProposedRosterModel], epoch: Int) = ([:], 0)
    /// The day picker last made for each club in this session (`dayPicker()`), which opens again
    /// while it has something to settle or knows more than Home: by club, as the proposed rosters
    /// are, so opening another club's picker never loses a command still to settle (T19).
    private var pickers: (models: [String: DayPickerModel], epoch: Int) = ([:], 0)
    /// The selected club's last picker and how many answers had changed it when the read that
    /// gave the Home shown started: a picker that has changed since knows more than Home, whose
    /// proposal's `version` doesn't move on a choice or a confirmation (T33).
    private var homeSawPicker: (picker: DayPickerModel, changes: Int)?
    /// A link held in memory until the tabs show, never written anywhere (book p9,
    /// `linkEntry.retention`; FQ135's default): one opened before any account showed, for the
    /// first account that shows; or one opened while an incomplete account's age or profile step
    /// shows, or an invitation set aside when the server ended the session or the account was
    /// found incomplete, for that account alone.
    private struct HeldInvitation {
        let token: InvitationToken
        /// The account it's for; nil for a link opened before any account showed, until one does.
        let accountID: String?
    }
    /// The link held until the tabs show. A newer link replaces it.
    private var pendingInvitation: HeldInvitation?
    /// A paste step's invitation, while it's checked or shown there.
    private struct PastedInvitation {
        weak var model: InvitationModel?
    }
    /// The paste steps' invitations, so that they're set aside with the root's.
    @ObservationIgnored private var pasted: [PastedInvitation] = []

    /// Why a session is being ended. Only the server's ending is said on A02-email ("Your sign-in
    /// ended. Enter your email to sign in again.", handoff 7's `auth.email.signedOut`), which then
    /// holds the address typed in this launch, if the sign-in model still has it (IMPL §4:
    /// "Retain the address if still available in the current flow; never reconstruct it from an
    /// account record"). A Leave the person asked for returns to an empty field (FQ93's default).
    /// The address is held in memory only, never kept or logged.
    private enum Ending: Equatable {
        case asked
        case byServer(address: String?)
    }

    let session: SessionManager
    let auth: any AuthService
    let accounts: any AccountService
    let clubService: any ClubService
    let calendar: any CalendarService
    let selection: any ClubSelectionStore
    let makeKey: @Sendable () -> IdempotencyKey
    let now: @Sendable () -> ContinuousClock.Instant
    let sleep: @Sendable (ContinuousClock.Instant) async throws -> Void
    let left: @MainActor () -> Void
    let began: @MainActor () -> Void
    /// Each roster Friends or + Add read for the selected club, with the account it was read for:
    /// the app keeps it as the share extension's roster cache (`docs/plans/ios-b2-spike-share.md`
    /// section 0.5). `forgetRoster` removes that cache and the adds kept for the app to finish,
    /// wherever the club selection is forgotten: Leave sign-in, and a launch with no session
    /// (T11; Q26). `settleRoster` hands each club list read's clubs, with its account, so a cache
    /// whose club the list no longer holds is removed (spec 07; T24).
    let keepRoster: @MainActor (MemberList, String) -> Void
    let forgetRoster: @MainActor () -> Void
    let settleRoster: @MainActor (Set<String>, String) -> Void
    /// The invitation links the account keeps (ADR-037): each club list read settles them, the
    /// setup lists and Club details made here share them, and Leave sign-in forgets them.
    let links: InvitationLinkBook
    /// This device's registration for pushes (spike S4, `docs/plans/ios-b2-spike-push.md`
    /// section 1), told when a sign-in begins, resumes or ends and when the account is complete;
    /// nil where nothing registers (the tests, the UI tests' fakes).
    let devices: DeviceRegistrar?

    /// What opening a push found (`open(_:)`), for the Lab's Push (S4) page: whether its club was
    /// selected, and whether Home then showed the day it named. Nothing of the club or the day:
    /// no id, no name.
    public struct PushOpened: Sendable, Equatable {
        public enum Club: Sendable, Equatable {
            /// The account was still being read: held until the club list answers.
            case waiting
            /// The list held the club: it is the selected one, and its Home is read.
            case selected
            /// The list doesn't hold it: Home stays as it was, with nothing of that club (T14).
            case notListed
            /// No account's tabs were showing (sign-in, the age or the profile, a Leave): nothing
            /// opened (T38).
            case notOpened
        }

        public enum Day: Sendable, Equatable {
            /// Home hasn't answered for the club yet, or no club was selected.
            case notRead
            /// Home's open day is the one the push named.
            case thatDay
            /// Another day of the club is open.
            case anotherDay
            /// No day of the club is open: it closed, or the club's Home is another kind.
            case noDay
        }

        public var club: Club
        public var day: Day

        public init(club: Club, day: Day = .notRead) {
            self.club = club
            self.day = day
        }
    }

    /// The last push opened in this launch, as `PushOpened` says, or nil.
    public private(set) var pushOpened: PushOpened?
    /// A push opened while the account was being read, until the club list's next answer, in the
    /// session it came in.
    private var heldPush: (clubID: String, occurrenceID: String, epoch: Int)?
    /// The day a push named, until Home answers for its club.
    private var pushedDay: (clubID: String, occurrenceID: String)?

    /// `calendar` reads an active or paused club's Home and, when it has no day, its schedule
    /// (B2). `left` runs each time Leave sign-in has ended the session, on the server and here,
    /// whether or not the device could forget it, and before sign-in shows: the app purges there
    /// what the account left behind, its connections. `selection` keeps the selected club across
    /// relaunches, and is forgotten before `left` runs. `links` is the app's one book of kept
    /// links, also forgotten before `left` runs (ADR-037, T11). `began` runs each time a verified
    /// code's session has been kept, before the account is read: the app forgets there what it
    /// recorded before this sign-in (the Lab's last push).
    public init(
        session: SessionManager, auth: any AuthService, accounts: any AccountService,
        clubs: any ClubService, calendar: any CalendarService, selection: any ClubSelectionStore,
        links: InvitationLinkBook = InvitationLinkBook(vault: InMemoryInvitationLinkVault()),
        makeKey: @escaping @Sendable () -> IdempotencyKey = { IdempotencyKey.make() },
        now: @escaping @Sendable () -> ContinuousClock.Instant = { .now },
        sleep: @escaping @Sendable (ContinuousClock.Instant) async throws -> Void = {
            try await Task.sleep(until: $0, clock: .continuous)
        },
        left: @escaping @MainActor () -> Void = {},
        began: @escaping @MainActor () -> Void = {},
        keepRoster: @escaping @MainActor (MemberList, String) -> Void = { _, _ in },
        forgetRoster: @escaping @MainActor () -> Void = {},
        settleRoster: @escaping @MainActor (Set<String>, String) -> Void = { _, _ in },
        devices: DeviceRegistrar? = nil
    ) {
        self.devices = devices
        self.keepRoster = keepRoster
        self.forgetRoster = forgetRoster
        self.settleRoster = settleRoster
        self.session = session
        self.auth = auth
        self.accounts = accounts
        self.clubService = clubs
        self.calendar = calendar
        self.selection = selection
        self.links = links
        self.makeKey = makeKey
        self.now = now
        self.sleep = sleep
        self.left = left
        self.began = began
    }

    /// At launch. With no session, what an account kept is forgotten before sign-in shows: its
    /// session can end out of the app's sight (a refresh that found it ended deletes it, and the
    /// app can be stopped before the root ends the account; a vault that refused both its delete
    /// and its blank write tries again only in that launch; from B4 the share extension refreshes
    /// too), and its choice and links shouldn't wait on the device for the next account (T11,
    /// ADR-037). A keychain that refuses the read for a moment is neither: the account's failure,
    /// with Retry, and everything kept (FQ89).
    public func start() async {
        await start(welcome: true)
    }

    /// `start()`, where a flow that finds no sign-in starts at Welcome only with `welcome`, and
    /// only if no link is held.
    private func start(welcome: Bool) async {
        guard leaving == nil else { return }
        route = .starting
        let signedIn: Bool
        do {
            signedIn = try await session.isSignedIn
        } catch {
            route = .failed(.other)
            return
        }
        guard signedIn else {
            selection.forget()
            forgetRoster()
            links.forget()
            devices?.noSession()
            return showSignIn(welcome: welcome)
        }
        devices?.resumed()
        route = .reading
        await readAccount()
    }

    /// Retry, on the failure line: the account, the clubs, a Leave sign-in that couldn't finish,
    /// or a session the device couldn't keep, where sign-in starts again with the address typed,
    /// so only the code is asked for again. If the keychain refuses the read there too, no
    /// account was read, since none was kept: the line stays the one that names what failed, with
    /// the address still typed (FQ89, T43).
    public func retry() async {
        if route == .leaveFailed { return await end(unfinished ?? .asked) }
        if route == .tabs { return await loadClubs() }
        if route == .signInNotKept {
            guard (try? await session.isSignedIn) != nil else { return }
            let typed = signIn?.email ?? ""
            // Only the code is asked for again: A02-email first, with no Welcome under it.
            await start(welcome: false)
            if route == .signIn { signIn?.email = typed }
            return
        }
        await start()
    }

    /// Leave sign-in, on A02-age and the Lab's Log out: "Leaving sign-in…" while it ends the
    /// session on the server and here, then Welcome, with A02-email empty (handoff 1). If the
    /// device couldn't forget the session, the failure line says so, with Retry, rather than show
    /// sign-in over a session still kept. One Leave runs at a time, and the first one's reason
    /// stands. `left` purges what the account left behind (T11).
    public func leave() async {
        await end(.asked)
    }

    /// An answer of "signed out" from the server ends the session as Leave sign-in does, and
    /// A02-email says the sign-in ended, with the address typed if the sign-in model still has it.
    private func endedByServer() async {
        await end(.byServer(address: signIn?.email))
    }

    private func end(_ ending: Ending) async {
        if let leaving { return await leaving.value }
        let task = Task { await self.endSession(ending) }
        leaving = task
        await task.value
        leaving = nil
    }

    private func endSession(_ ending: Ending) async {
        unfinished = nil
        epoch += 1
        signIn = nil
        profile = nil
        account = nil
        // A session the server ended keeps the invitation's intent through the next sign-in, in
        // memory only and for the same account (book p9; FQ135). Leave sign-in forgets it.
        let shown = setAsideInvitations()
        if case .byServer = ending {
            if let shown { pendingInvitation = shown }
        } else {
            pendingInvitation = nil
            createHeld = nil
        }
        forgetClubs()
        // What a push opened for the account left isn't kept past it (T11), a push held for it
        // included.
        pushOpened = nil
        selection.forget()
        forgetRoster()
        links.forget()
        route = .leaving
        // Before the session is signed out: a registration in flight is cancelled and the
        // secret kept as a pending removal; it is sent once the connections are made again.
        devices?.signingOut()
        let forgotten = await session.signOut()
        left()
        devices?.signedOut()
        guard forgotten else {
            unfinished = ending
            route = .leaveFailed
            return
        }
        showSignIn(after: ending)
    }

    /// Home, Friends and Memories, each time the tabs show or Retry is tapped.
    public func loadClubs() async {
        await loadClubs(losing: nil)
    }

    /// The list, read again `losing` the selected club when Home found it no longer as the list
    /// had it (`loadHome(relisting:)`), or the club found so earlier and not yet replaced by a
    /// choice (`lostClubID`). If the list still holds it, its Home is read again, told it's
    /// relisting; if not, Home shows the club lost (H01-access-lost), with no other club put in
    /// its place unannounced (handoffs 5 and 6, `deniedHeader`), until one is chosen. Only the
    /// newest read's answer counts (`listReads`), and a read of Home still out is left behind
    /// (`homeReads`). A successful answer settles the kept links: a club it no longer holds has
    /// its links purged (ADR-037). A failed read changes none of them.
    private func loadClubs(losing lost: String?) async {
        let lost = lost ?? lostClubID
        lostClubID = lost
        listReads += 1
        homeReads += 1
        let asked = (epoch, listReads)
        clubs = .loading
        acceptedInvitations = []
        selectedClubID = nil
        home = .loading
        homeTimer?.cancel()
        homeTimer = nil
        let stamp = links.beginRead()
        let answer: Result<ClubList, APIFailure>
        do {
            answer = .success(try await accounts.clubs())
        } catch {
            answer = .failure(error)
        }
        guard asked == (epoch, listReads) else { return }
        if case .success(let list) = answer, let account {
            links.settle(list, stamp: stamp, account: account.id)
            settleRoster(Set(list.clubs.map(\.id)), account.id)
            acceptedInvitations = list.invitations.map {
                AcceptedInvitation(
                    $0,
                    linkHeld: links.received(invitation: $0.invitationID, account: account.id)?
                        .token != nil)
            }
        }
        // A push opened while the account was read is the person's choice of its club, if the
        // list holds it, before the club kept or one found lost (`open(_:)`).
        var pushed: (clubID: String, occurrenceID: String)?
        if case .success(let list) = answer, let held = heldPush, held.epoch == epoch {
            heldPush = nil
            if list.clubs.contains(where: { $0.id == held.clubID }) {
                pushed = (held.clubID, held.occurrenceID)
            } else {
                pushOpened = PushOpened(club: .notListed)
            }
        }
        switch answer {
        case .success(let list) where !list.clubs.isEmpty:
            clubs = .listed(list)
            if let pushed {
                lostClubID = nil
                pushOpened = PushOpened(club: .selected)
                pushedDay = pushed
                await choose(pushed.clubID)
                return
            }
            if let lost, !list.clubs.contains(where: { $0.id == lost }) {
                home = .lost
                return
            }
            lostClubID = nil
            let kept = account.flatMap { selection.club(for: $0.id) }
            let chosen = list.clubs.first { $0.id == kept } ?? list.clubs[0]
            await choose(chosen.id, relisting: lost != nil)
        case .success:
            lostClubID = nil
            clubs = .noClub
        case .failure(.profileIncomplete):
            // The account changed since it was read. If it still reads as complete, the two
            // answers disagree: a failure, not a loop. If the read says the session ended, the
            // server ended it.
            let reread: Result<Account, APIFailure>
            do {
                reread = .success(try await accounts.me())
            } catch {
                reread = .failure(error)
            }
            guard asked == (epoch, listReads) else { return }
            switch reread {
            case .success(let account) where !Self.isComplete(account):
                await show(account)
            case .failure(.signedOut):
                await endedByServer()
            default:
                clubs = .failed(.other)
            }
        case .failure(.signedOut):
            await endedByServer()
        case .failure(let failure):
            clubs = .failed(failure == .network ? .network : .other)
        }
    }

    /// The switcher's choice: the club becomes the selected one, is kept for this account, and
    /// its Home is read. A club the list doesn't hold, or the one already selected, changes
    /// nothing.
    public func select(_ clubID: String) async {
        guard case .listed(let list) = clubs, clubID != selectedClubID,
            list.clubs.contains(where: { $0.id == clubID })
        else { return }
        lostClubID = nil
        await choose(clubID)
    }

    /// The selected club, from the list, while it holds clubs.
    public var selectedClub: ClubSummary? {
        guard case .listed(let list) = clubs else { return nil }
        return list.clubs.first { $0.id == selectedClubID }
    }

    /// Club details and its members list for the selected club (`ClubDetailsModel`), or nil
    /// while none is selected. Its answers count only while the session it was made in lasts and
    /// the club is still the selected one; a club no longer the caller's to read has the list
    /// read again, which decides, as Home's does (`loadHome`); a `signedOut` answer ends the
    /// session. Its members answers settle the account's kept links (ADR-037).
    public func clubDetails() -> ClubDetailsModel? {
        guard let club = selectedClub else { return nil }
        let made = epoch
        return ClubDetailsModel(
            club: club, service: clubService, links: account.map { (links, $0.id) },
            current: { [weak self] in
                guard let self else { return false }
                return epoch == made && selectedClubID == club.id
            },
            gone: { [weak self] in await self?.loadClubs() },
            signedOut: { [weak self] in await self?.endedByServer() })
    }

    /// The club's week (`G05-schedule`) and its local times for the selected club
    /// (`docs/plans/ios-b2-club-week.md` section 2), or nil. `shown` is the club as the screen
    /// that opens it last read it (Club details' answer), used when it's the selected club's, so
    /// the week says new days are paused from the latest word; otherwise the list's. Its answers
    /// count only while the session it was made in lasts and the club is still the selected
    /// one; a not found has the list read again, which decides; a `signedOut` answer ends the
    /// session.
    public func clubWeek(_ shown: ClubSummary? = nil, deviceZone: TimeZone = .autoupdatingCurrent)
        -> ClubWeekModel?
    {
        guard route == .tabs, let selected = selectedClub else { return nil }
        let club = shown.flatMap { $0.id == selected.id ? $0 : nil } ?? selected
        let made = epoch
        return ClubWeekModel(
            club: club, clubs: clubService, calendar: calendar, deviceZone: deviceZone,
            current: { [weak self] in
                guard let self else { return false }
                return epoch == made && selectedClubID == club.id
            },
            gone: { [weak self] in await self?.loadClubs() },
            signedOut: { [weak self] in await self?.endedByServer() },
            lastPicker: { [weak self] in self?.lastPicker(of: club.id) })
    }

    /// Who reads a club's roster: Friends, or + Add's picker, each with its own models.
    private enum RosterReader: Hashable, Sendable {
        case friends, add
    }

    /// For each reader, the club whose roster last answered not found and had the list read
    /// again, until that reader's next roster is made: that one, if it's for the same club, is
    /// relisting (`FriendsModel`). Kept per reader, so neither takes the mark the other needs.
    @ObservationIgnored private var rosterRelisting: [RosterReader: String] = [:]

    /// Friends' roster for the selected club (`docs/plans/ios-b2-friends.md` section 2), while
    /// the tabs show it and it is active or paused, or nil: a club that hasn't started has no
    /// roster to read (handoff 12's frame 12), and a suspended one shows every tab's denial. Its
    /// answers count only while the session it was made in lasts and the club is still the
    /// selected one; a not found has the list read again, which decides, and if the list still
    /// holds the club, the roster made next for it fails on another not found instead of reading
    /// the list again, as Home does (`loadHome(relisting:)`); a `signedOut` answer ends the
    /// session.
    public func friends(deviceZone: TimeZone = .autoupdatingCurrent) -> FriendsModel? {
        roster(for: .friends, deviceZone: deviceZone)
    }

    /// + Add's own read of the selected club's roster (`docs/plans/ios-b2-add-picker.md` section
    /// 2): Friends' roster, made the same way and on the same terms, with its own relisting mark,
    /// so the picker's not found never takes the mark Friends' next roster needs, nor Friends'
    /// the picker's.
    public func addRoster(deviceZone: TimeZone = .autoupdatingCurrent) -> FriendsModel? {
        roster(for: .add, deviceZone: deviceZone)
    }

    private func roster(for reader: RosterReader, deviceZone: TimeZone) -> FriendsModel? {
        let relisting = rosterRelisting.removeValue(forKey: reader)
        guard route == .tabs, let club = selectedClub,
            club.state == .active || club.state == .paused
        else { return nil }
        let made = epoch
        return FriendsModel(
            club: club, clubs: clubService, deviceZone: deviceZone,
            current: { [weak self] in
                guard let self else { return false }
                return epoch == made && selectedClubID == club.id
            },
            relisting: relisting == club.id,
            gone: { [weak self] in
                self?.rosterRelisting[reader] = club.id
                await self?.loadClubs()
            },
            signedOut: { [weak self] in await self?.endedByServer() },
            read: { [weak self] list in
                guard let self, epoch == made, let account else { return }
                keepRoster(list, account.id)
            })
    }

    /// `G01-create` as the tabs first show, once, after Welcome's Create a club
    /// (`createsClubOnArrival`), or nil.
    public func arrivalCreate() -> CreateClubModel? {
        guard createsClubOnArrival else { return nil }
        createsClubOnArrival = false
        return createClub()
    }

    /// Naming a new club (`G01-create`), while the tabs show an account. Its answers count only in
    /// the session it was made in. Once the club is made it becomes this account's selected club
    /// and the list is read again, so the tabs show it; a `signedOut` answer ends the session.
    public func createClub() -> CreateClubModel? {
        guard route == .tabs, let account else { return nil }
        let made = epoch
        return CreateClubModel(
            service: clubService, makeKey: makeKey,
            current: { [weak self] in self?.epoch == made },
            created: { [weak self] detail in
                guard let self, self.epoch == made else { return }
                self.selection.keep(detail.club.id, for: account.id)
                // Making a club is a choice: a club lost before gives way to it.
                self.lostClubID = nil
                await self.loadClubs()
            },
            signedOut: { [weak self] in await self?.endedByServer() })
    }

    /// The setup list for `club`, which the account made or proposes people in
    /// (`G01-invite-people`), with the account's kept links. Its answers count only in the session
    /// it was made in, whichever club is selected; a club no longer the caller's to read has the
    /// list read again, which decides, as Club details does; a `signedOut` answer ends the session.
    public func invitations(for club: ClubRef) -> InvitationListModel? {
        guard route == .tabs, let account else { return nil }
        let made = epoch
        return InvitationListModel(
            club: club, accountID: account.id, service: clubService, book: links,
            makeKey: makeKey,
            current: { [weak self] in self?.epoch == made },
            gone: { [weak self] in await self?.loadClubs() },
            signedOut: { [weak self] in await self?.endedByServer() })
    }

    /// The proposed roster of `club`, a club that hasn't started (`G05-members-proposed`), while
    /// the tabs show an account: the one made before for the same club in this session, while it is
    /// still open, whatever other club's roster was opened since, so a decision on it keeps its
    /// keys (T19) however often Review members opens it, or a new one. (A decision from Members'
    /// `G03-approve` on the same revision is that screen's own, with its own keys; the server keeps
    /// one decision per member per revision, so neither can record a second.) Its answers count
    /// only in the session it was made in, whichever club is selected, as the setup list's do; a
    /// club no longer a proposal the caller can read has the list read again, which decides, as
    /// Home does; a `signedOut` answer ends the session.
    public func proposedRoster(of club: ClubRef) -> ProposedRosterModel? {
        guard route == .tabs, account != nil else { return nil }
        if proposing.epoch != epoch { proposing = ([:], epoch) }
        if let kept = proposing.models[club.id], !kept.closed { return kept }
        let made = epoch
        let model = ProposedRosterModel(
            club: club, service: clubService, makeKey: makeKey,
            current: { [weak self] in self?.epoch == made },
            gone: { [weak self] in await self?.loadClubs() },
            signedOut: { [weak self] in await self?.endedByServer() })
        proposing.models[club.id] = model
        return model
    }

    /// The day picker (`G04`) on the proposal H01-confirm-days holds, while Home shows it for the
    /// selected club, or nil. Its answers count only while the session it was made in lasts and
    /// the club is still the selected one; a `signedOut` answer ends the session. Each opening is
    /// a new picker on Home's last read, which is read again once the picker leaves
    /// (`docs/plans/ios-b2-choose-days.md` section 1), except that the last picker opens again,
    /// in whatever form it shows, while it is still current and open and either an answer has
    /// changed it since the read that gave Home started (so it never goes back to an older
    /// proposal, nor from a receipt to the choices), or it has a command out or one to settle in
    /// the proposal Home shows (one command at a time, T19).
    public func dayPicker() -> DayPickerModel? {
        guard route == .tabs, case .confirmDays(let choosing) = home,
            selectedClubID == choosing.club.id
        else { return nil }
        return picker(on: choosing.proposal, of: choosing.club, saw: homeSawPicker)
    }

    /// The day picker from the club's week (`docs/plans/ios-b2-club-week.md` section 1): on the
    /// open proposal the week shows, from its "Choose your day" row or, once the viewer has
    /// confirmed, their own row (`G04-own-confirmed`), while the week is the selected club's and
    /// its session goes on, or nil. As from Home (`dayPicker()`), the club's last picker opens
    /// again while it is current and open and either an answer has changed it since the read that
    /// gave the week started, or it has a command out or one to settle in the proposal the week
    /// shows: one picker per club, whichever screen opens it, so two commands are never in
    /// flight at once (T19).
    public func dayPicker(from week: ClubWeekModel) -> DayPickerModel? {
        guard route == .tabs, selectedClubID == week.club.id, week.current(),
            case .loaded(let shown) = week.week, let proposal = shown.proposal
        else { return nil }
        return picker(on: proposal, of: shown.club, saw: week.sawPicker)
    }

    /// The club's last picker, as `dayPicker()` and `dayPicker(from:)` give it back, or a new one
    /// on `proposal`. `saw` is the club's last picker and its changes as the read that gave the
    /// screen's proposal started.
    private func picker(
        on proposal: ScheduleProposal, of club: ClubRef,
        saw: (picker: DayPickerModel, changes: Int)?
    ) -> DayPickerModel? {
        guard let account else { return nil }
        if let last = lastPicker(of: club.id), last.current(), last.phase != .closed {
            let seen = saw?.picker === last ? saw?.changes : nil
            if last.changes > (seen ?? 0) || (!last.isSettled && last.proposal.id == proposal.id) {
                return last
            }
        }
        let made = epoch
        let picker = DayPickerModel(
            club: club, viewerName: account.displayName ?? "", proposal: proposal,
            service: calendar, makeKey: makeKey,
            current: { [weak self] in
                guard let self else { return false }
                return epoch == made && selectedClubID == club.id
            },
            signedOut: { [weak self] in await self?.endedByServer() })
        if pickers.epoch != epoch { pickers = ([:], epoch) }
        pickers.models[club.id] = picker
        return picker
    }

    /// The day picker last made for the club in this session, if any.
    private func lastPicker(of clubID: String) -> DayPickerModel? {
        pickers.epoch == epoch ? pickers.models[clubID] : nil
    }

    /// An invitation link, from the link handler. While the tabs show an account it's presented at
    /// once, checking, in place of any shown before: a newer link wins. Otherwise it's held in
    /// memory and presented once the tabs show, after the club list's read, so nothing of the
    /// club shows before sign-in (book p9; FQ135).
    public func open(_ token: InvitationToken) async {
        guard route == .tabs, let account else {
            pendingInvitation = HeldInvitation(token: token, accountID: profile?.account.id)
            // Welcome is skipped, or Create a club replaced (`SignInModel.received()`).
            if route == .signIn { signIn?.received() }
            return
        }
        pendingInvitation = nil
        await present(token, for: account)
    }

    /// An accepted invitation the club list holds: `G03-waiting` from the list's words, with no
    /// call and no token, so a session that ends while it shows holds nothing of it to check again
    /// (handoff 9's `states.waiting.token`); `G03-declined`; or, for a changed roster, the kept
    /// token checked (`G02-changed`), or, with none kept, the link opened again (FQ136). Gives
    /// back the model it showed, even once a check that joined has let it go (`opening`), so the
    /// tabs can take its screen off in the same action (`TabsView.acceptedAnswered`).
    @discardableResult
    public func openAccepted(_ accepted: MyInvitation) async -> InvitationModel? {
        guard route == .tabs, let account else { return nil }
        let kept = links.received(invitation: accepted.invitationID, account: account.id)?.token
        let model: InvitationModel
        switch accepted.state {
        case .waiting:
            model = makeInvitation(nil, state: .waiting(clubName: accepted.clubName), for: account)
        case .didNotGoAhead:
            // The invitation has ended: its token goes (the contract's `MyInvitationState`).
            if let kept { links.dropReceived(kept, account: account.id) }
            model = makeInvitation(
                nil, state: .didNotGoAhead(inviterName: accepted.inviterName), for: account)
        case .rosterChanged:
            guard let kept else {
                model = makeInvitation(
                    nil,
                    state: .reopenLink(
                        clubName: accepted.clubName, inviterName: accepted.inviterName),
                    for: account)
                break
            }
            return await present(kept, for: account)
        }
        setInvitation(model)
        return model
    }

    /// Not now, Done and Close invitation: nothing is granted or changed (handoff 1).
    public func closeInvitation() {
        setInvitation(nil)
    }

    /// The paste step, `G02-link-entry-signed-in`, while the tabs show an account. It checks a
    /// link on its own screen and hands over the invitation it found (handoff 4); once the session
    /// it was made in has ended, or while the tabs don't show, it checks nothing.
    public func linkEntry() -> InvitationLinkEntryModel? {
        guard route == .tabs, let account else { return nil }
        let made = epoch
        return InvitationLinkEntryModel(
            make: { [weak self] token in
                guard let self, self.epoch == made, self.route == .tabs else { return nil }
                let model = self.makeInvitation(token, state: .checking, for: account)
                self.pasted.removeAll { $0.model == nil }
                self.pasted.append(PastedInvitation(model: model))
                return model
            },
            released: { [weak self] model in
                // Left (Back), replaced by the next Continue's, or done (the club opened): closed,
                // and no longer set aside. Its check may have kept or dropped a link a row names.
                model.close()
                self?.pasted.removeAll { $0.model == nil || $0.model === model }
                self?.rereadLinksHeld()
            })
    }

    @discardableResult
    private func present(_ token: InvitationToken, for account: Account) async -> InvitationModel {
        let model = makeInvitation(token, state: .checking, for: account)
        setInvitation(model)
        await model.check()
        return model
    }

    /// The shown invitation and the paste steps', closed and let go; gives the link of the one shown
    /// (the root's first, then the paste steps' from the last made), held for the account it was
    /// shown to. One that has joined or ended (`opening`, `expired`, `didNotGoAhead`,
    /// `unavailable`) is held by none: its token has been dropped.
    private func setAsideInvitations() -> HeldInvitation? {
        let pastedModels = pasted.compactMap(\.model)
        let shown = ([invitation].compactMap { $0 } + pastedModels.reversed())
            .first { model in
                guard model.token != nil else { return false }
                switch model.state {
                case .opening, .expired, .didNotGoAhead, .unavailable: return false
                default: return true
                }
            }
        let held = shown.flatMap { model in
            model.token.map { HeldInvitation(token: $0, accountID: model.accountID) }
        }
        for model in pastedModels { model.close() }
        pasted = []
        setInvitation(nil)
        return held
    }

    /// The invitation shown, in place of the one before, which is closed: an answer still on its
    /// way for it keeps nothing. The one closed may have kept or dropped a link a row names.
    private func setInvitation(_ model: InvitationModel?) {
        invitation?.close()
        invitation = model
        rereadLinksHeld()
    }

    /// Each accepted invitation's `linkHeld`, read again from the kept links: a check or a pasted
    /// link keeps or drops a token after the list was read, and a changed roster's row says
    /// whether the link is on this phone and opens accordingly (handoff 9's `roster_changed`
    /// rows, T49). Nothing changes when every row reads as it did.
    private func rereadLinksHeld() {
        guard let account, !acceptedInvitations.isEmpty else { return }
        let reread = acceptedInvitations.map { row in
            let kept = links.received(invitation: row.invitation.invitationID, account: account.id)
            return AcceptedInvitation(row.invitation, linkHeld: kept?.token != nil)
        }
        if reread != acceptedInvitations { acceptedInvitations = reread }
    }

    /// An invitation's model, for this session. Once the account has joined, the club is kept as
    /// its selected club and the list read again, so Home opens on it, and the invitation then
    /// closes; a `signedOut` answer ends the session.
    private func makeInvitation(
        _ token: InvitationToken?, state: InvitationModel.State, for account: Account
    ) -> InvitationModel {
        let made = epoch
        weak var created: InvitationModel?
        let model = InvitationModel(
            token: token, state: state, service: clubService, book: links, account: account.id,
            makeKey: makeKey,
            current: { [weak self] in self?.epoch == made },
            joined: { [weak self] club in
                guard let self, self.epoch == made else { return }
                self.selection.keep(club.id, for: account.id)
                // Joining a club is a choice: a club lost before gives way to it.
                self.lostClubID = nil
                await self.loadClubs()
                guard self.epoch == made, let created, self.invitation === created else {
                    return
                }
                self.setInvitation(nil)
            },
            joinedWhileClosed: { [weak self] in
                // An Accept the person left with Back, which the server joined all the same: the
                // list is read again so Home shows the club, and nothing is selected or opened.
                // Only while the tabs show the session the model was made in.
                guard let self, self.epoch == made, self.route == .tabs else { return }
                await self.loadClubs()
            },
            waited: { [weak self] in
                // The server accepted and the invitation waits on the members: the list is read
                // again, under G03-waiting, so its row is there when the person comes back to
                // Home or the switcher (handoff 9's `acceptedInvitations`). Only while the tabs
                // show the session the model was made in.
                guard let self, self.epoch == made, self.route == .tabs else { return }
                await self.loadClubs()
            },
            signedOut: { [weak self] in
                guard let self, self.epoch == made else { return }
                await self.endedByServer()
            })
        created = model
        return model
    }

    private func choose(_ clubID: String, relisting: Bool = false) async {
        selectedClubID = clubID
        if let account { selection.keep(clubID, for: account.id) }
        await loadHome(relisting: relisting)
    }

    /// Home for the selected club, each time it's selected and on Home's Retry. A club that
    /// hasn't started is read: its details, then its open revision, if it has one, for the
    /// caller's own decision (never anyone else's: book p30, T33), which asks for a review only
    /// while that revision is open. A suspended club needs no call; an active or a paused one's
    /// Home is read from the calendar (`loadDays(of:relisting:asked:keeping:pushed:)`).
    ///
    /// When the details or the revision answer not found, or the details say the club is no
    /// longer one that hasn't started, the club has changed since the list was read: suspended,
    /// say, which its reads answer as not found (T9, spec 22), or started. Then the list is read
    /// again, once, and decides, rather than Home failing under a club the server no longer
    /// shows as listed (handoffs 5 and 6, `deniedHeader`: "Avoid using a denied selected-club
    /// record or cache"). While it's read, the tabs show the list's loading form under the
    /// header with no club, and a switcher that was open closes. If the list read again still
    /// leads here, Home fails, and its Retry starts over. Only that one chain of reads is told
    /// it's reading the list again (`relisting`), so another club chosen meanwhile, or a new
    /// session, starts with its own one read of the list.
    ///
    /// A revision no longer open between the two reads asks for no review, though one that
    /// replaced it may wait on the caller: Home asks for it at its next read.
    public func loadHome() async {
        await loadHome(relisting: false)
    }

    /// Home read again for the selected club, keeping what shows until the answer comes: when the
    /// app returns to the foreground, and when the next day opens or the open one closes
    /// (`homeTimer`). Only an active or paused club's Home, once shown, is read again so; a read
    /// already out, a failure and every other Home stay as they are (`docs/plans/ios-b2-home.md`
    /// section 3). If the read fails for want of an answer, or with a refusal, what shows stays
    /// while it's still true and the server hasn't just said otherwise (`stillTrue`), and so does
    /// its own read again; otherwise the failure shows, with Retry.
    public func refreshHome() async {
        switch home {
        case .waiting, .quiet, .paused, .confirmDays, .noDays, .notInThisBuild:
            await loadHome(relisting: false, refreshing: true)
        case .loading, .awaiting, .unavailable, .lost, .failed:
            return
        }
    }

    private func loadHome(relisting: Bool, refreshing: Bool = false) async {
        guard let club = selectedClub else { return }
        homeReads += 1
        homeTimer?.cancel()
        homeTimer = nil
        let asked = (epoch, homeReads)
        // The day a push named for this club, noted by this read alone (`open(_:)`).
        let pushed = pushedDay?.clubID == club.id ? pushedDay?.occurrenceID : nil
        pushedDay = nil
        switch club.state {
        case .suspended:
            if pushed != nil { pushOpened?.day = .noDay }
            home = .unavailable
            return
        case .active, .paused:
            let shown = refreshing ? home : nil
            if !refreshing { home = .loading }
            return await loadDays(
                of: club, relisting: relisting, asked: asked, keeping: shown, pushed: pushed)
        case .proposed:
            if pushed != nil { pushOpened?.day = .noDay }
        }
        home = .loading
        // Whether Home asks for a review, or nil when the club is no longer one that hasn't
        // started.
        let answer: Result<Bool?, APIFailure>
        do {
            let detail = try await clubService.club(club.id)
            // Left behind meanwhile, by Leave sign-in or another club: nothing more is read.
            guard asked == (epoch, homeReads) else { return }
            if detail.club.state != .proposed {
                answer = .success(nil)
            } else if let revisionID = detail.openRevisionID {
                let revision = try await clubService.rosterRevision(revisionID)
                answer = .success(revision.state == .open && revision.myDecision == .pending)
            } else {
                answer = .success(false)
            }
        } catch {
            answer = .failure(error)
        }
        guard asked == (epoch, homeReads) else { return }
        switch answer {
        case .success(let review?):
            home = .awaiting(review: review)
        case .success(nil), .failure(.notFound):
            guard !relisting else {
                home = .failed(.other)
                return
            }
            await loadClubs(losing: club.id)
        case .failure(.signedOut):
            await endedByServer()
        case .failure(let failure):
            home = .failed(failure == .network ? .network : .other)
        }
    }

    /// An active or paused club's Home (`getHome`; `docs/plans/ios-b2-home.md` section 1): the
    /// mode the server chose from its own clock (T1, T5), shown as it is. With no day, the
    /// schedule says whether the caller still chooses in the open proposal (H01-confirm-days) or
    /// not (H01-no-days). A mode for a club that is no longer active or paused (`unavailable`,
    /// `awaiting_activation`) and a not-found read the list again, as a club that hasn't started
    /// does above; no date is ever made up where none is sent (T49).
    private func loadDays(
        of club: ClubSummary, relisting: Bool, asked: (Int, Int), keeping shown: Home?,
        pushed: String? = nil
    ) async {
        // What the day picker had answered as this read started (`homeSawPicker`).
        let saw = lastPicker(of: club.id).map { (picker: $0, changes: $0.changes) }
        // Nil when the club is no longer active or paused.
        let answer: Result<Home?, APIFailure>
        // Whether Home answered `no_days`, so that a failure after it is the schedule's.
        var noDays: ClubDaysHome?
        do {
            let read = try await calendar.home(of: club.id)
            guard asked == (epoch, homeReads) else { return }
            if let pushed { notePushed(day: pushed, in: read.mode) }
            switch read.mode {
            case .unavailable, .awaitingActivation:
                answer = .success(nil)
            case .day(let day, let next, _):
                // An empty page for a member who joined after the day started collecting may
                // still hold drops added before they joined, which aren't theirs (spec 07, T15):
                // "Nothing added for this day." could be untrue, so the day keeps FQ90's form
                // until B4 and B5 build H01-first-drop and R01-joined-later.
                answer = .success(
                    day.holdsCards || day.joinedLater
                        ? .notInThisBuild
                        : .quiet(
                            QuietHome(
                                serverClock: read.serverClock, club: read.club, day: day,
                                next: next, paused: club.state == .paused)))
            case .waiting(let next, let recentDays):
                answer = .success(
                    .waiting(
                        WaitingHome(
                            serverClock: read.serverClock, club: read.club,
                            clubToday: read.clubToday, next: next, pastDay: recentDays.first,
                            paused: club.state == .paused)))
            case .paused:
                answer = .success(.paused)
            case .noDays(let recentDays):
                let days = ClubDaysHome(
                    serverClock: read.serverClock, club: read.club, pastDay: recentDays.first)
                noDays = days
                let proposal = try await calendar.clubSchedule(of: club.id).proposal
                if let proposal, proposal.state == .open, proposal.myState == .choosing {
                    answer = .success(
                        .confirmDays(ChoosingHome(club: read.club, proposal: proposal)))
                } else {
                    answer = .success(.noDays(days))
                }
            }
        } catch {
            answer = .failure(error)
        }
        guard asked == (epoch, homeReads) else { return }
        switch answer {
        case .success(let shown?):
            home = shown
            homeSawPicker = saw
            scheduleHomeRead(after: shown, asked: asked)
        case .success(nil), .failure(.notFound):
            guard !relisting else {
                home = .failed(.other)
                return
            }
            await loadClubs(losing: club.id)
        case .failure(.signedOut):
            await endedByServer()
        case .failure(let failure):
            // Kept, the Home shown keeps what its own read saw.
            if let shown, stillTrue(shown, noDays: noDays != nil) {
                // A no-days Home takes the past day this answer sent, so a day the server has
                // dropped never stays on its card (T24, T49).
                var kept = shown
                if case .noDays = shown, let noDays { kept = .noDays(noDays) }
                home = kept
                scheduleHomeRead(after: kept, asked: asked)
                return
            }
            home = .failed(failure == .network ? .network : .other)
        }
    }

    /// Whether a Home shown before a refresh that failed still holds: a waiting Home until its
    /// day opens, a quiet day until it closes, by the server's clock as its answer set it (T1);
    /// one with no instant of its own, until an answer says otherwise. When Home answered
    /// `no_days` and only the schedule read after it failed, that answer says otherwise for any
    /// Home with a day: only one with no day holds (T49), a no-days Home with that answer's past
    /// day (`loadDays`).
    private func stillTrue(_ shown: Home, noDays: Bool) -> Bool {
        if noDays {
            switch shown {
            case .noDays, .confirmDays: return true
            default: return false
            }
        }
        switch shown {
        case .waiting(let waiting):
            return waiting.serverClock.now(at: now()) < waiting.next.revealAt
        case .quiet(let quiet):
            return quiet.serverClock.now(at: now()) < quiet.day.occurrence.closeAt
        default:
            return true
        }
    }

    /// After a waiting Home, Home is read again when the next day's `reveal_at` arrives; after a
    /// quiet day's, when its `close_at` does: both by the server's clock, as the response's
    /// `server_now` set it and the device's continuous clock has run since (T1), never the
    /// device's wall clock. At least a second on, so an answer that still says the same never
    /// asks again at once. Any other read of Home cancels it.
    private func scheduleHomeRead(after shown: Home, asked: (Int, Int)) {
        let target: Date
        let clock: ServerClock
        switch shown {
        case .waiting(let waiting):
            (target, clock) = (waiting.next.revealAt, waiting.serverClock)
        case .quiet(let quiet):
            (target, clock) = (quiet.day.occurrence.closeAt, quiet.serverClock)
        default:
            return
        }
        let start = now()
        let wait = max(target.timeIntervalSince(clock.now(at: start)), 1)
        let wake = start + .milliseconds(Int64((wait * 1000).rounded(.up)))
        homeTimer = Task { [weak self, sleep] in
            do {
                try await sleep(wake)
            } catch {
                return
            }
            guard let self, asked == (self.epoch, self.homeReads) else { return }
            // This task is the timer: the read it starts mustn't cancel it, or that read would
            // run cancelled, and on a phone a cancelled read fails.
            self.homeTimer = nil
            await self.refreshHome()
        }
    }

    /// A tapped push (`docs/plans/ios-b2-spike-push.md` section 2.2; T38, T14): its club, if the
    /// account's list holds it, becomes the selected one, as the switcher's choice does, and its
    /// Home is read, which rechecks access; a club the list doesn't hold changes nothing. While the
    /// account is still being read (a launch from the push, a read that failed and waits for Retry,
    /// or the list loading or failed), the push is held in memory until the list's next answer.
    /// Anywhere else (sign-in, the age or the profile, a Leave) nothing opens, and a held push is
    /// let go when the session ends, sign-in shows or the account reads as incomplete: a push that
    /// reaches the phone after a logout opens nothing (FQ151). A push this build can't read
    /// (`PushOpen.home`) opens the app as it is.
    public func open(_ push: PushOpen) async {
        guard case .day(let clubID, let occurrenceID) = push else { return }
        heldPush = nil
        pushedDay = nil
        switch route {
        case .tabs:
            switch clubs {
            case .listed(let list):
                guard list.clubs.contains(where: { $0.id == clubID }) else {
                    pushOpened = PushOpened(club: .notListed)
                    return
                }
                lostClubID = nil
                pushOpened = PushOpened(club: .selected)
                pushedDay = (clubID, occurrenceID)
                if selectedClubID == clubID {
                    await loadHome(relisting: false)
                } else {
                    await choose(clubID)
                }
            case .noClub:
                pushOpened = PushOpened(club: .notListed)
            case .loading, .failed:
                heldPush = (clubID, occurrenceID, epoch)
                pushOpened = PushOpened(club: .waiting)
            }
        case .starting, .reading, .failed:
            heldPush = (clubID, occurrenceID, epoch)
            pushOpened = PushOpened(club: .waiting)
        case .signIn, .confirmAge, .profile, .leaving, .leaveFailed, .signInNotKept:
            pushOpened = PushOpened(club: .notOpened)
        }
    }

    /// Home's answer for the club a push named: whether its open day is the day named.
    private func notePushed(day occurrenceID: String, in mode: ClubHome.Mode) {
        if case .day(let open, _, _) = mode {
            pushOpened?.day = open.occurrence.id == occurrenceID ? .thatDay : .anotherDay
        } else {
            pushOpened?.day = .noDay
        }
    }

    /// Nothing of a club outlives the account that read it (T11).
    private func forgetClubs() {
        clubs = .loading
        acceptedInvitations = []
        selectedClubID = nil
        home = .loading
        homeReads += 1
        homeTimer?.cancel()
        homeTimer = nil
        lostClubID = nil
        proposing = ([:], epoch)
        pickers = ([:], epoch)
        homeSawPicker = nil
        createsClubOnArrival = false
        // A push held for the account left opens nothing (T38).
        if heldPush != nil { pushOpened = PushOpened(club: .notOpened) }
        heldPush = nil
        pushedDay = nil
    }

    /// Welcome, or A02-email first: empty unless the server ended the sign-in before while the
    /// address was still in memory (`Ending`). The flow starts at Welcome with `welcome` and no
    /// link held, and never after the server ended the sign-in, whose words are for someone
    /// already here (`docs/plans/ios-b1-welcome.md` section 2). Its paste step's link is held
    /// here, in memory, for the first account that shows, and let go when the person walks back
    /// from it.
    private func showSignIn(after ending: Ending? = nil, welcome: Bool = true) {
        profile = nil
        account = nil
        forgetClubs()
        let asked = epoch
        var endedByServer = false
        var address: String?
        if case .byServer(let typed) = ending {
            endedByServer = true
            address = typed
        }
        let welcomes = welcome && !endedByServer && pendingInvitation == nil
        // Welcome's routes are chosen again there.
        if welcomes { createHeld = nil }
        let model = SignInModel(
            auth: auth,
            verified: { [weak self] verified in
                guard let self, self.epoch == asked else { return }
                await self.signedIn(verified)
            }, signInEnded: endedByServer,
            welcome: welcomes,
            hold: { [weak self] token in
                guard let self, self.epoch == asked, self.route == .signIn else { return }
                self.pendingInvitation = HeldInvitation(token: token, accountID: nil)
            },
            letGo: { [weak self] token in
                guard let self, self.epoch == asked, let held = self.pendingInvitation else {
                    return
                }
                if let token {
                    if held.token == token { self.pendingInvitation = nil }
                } else if held.accountID == nil {
                    self.pendingInvitation = nil
                }
            },
            now: now, sleep: sleep)
        if let address { model.email = address }
        signIn = model
        route = .signIn
    }

    private func signedIn(_ verified: AuthSession) async {
        if signIn?.way == .createClub { createHeld = HeldCreate(accountID: nil) }
        do {
            try await session.begin(verified)
        } catch {
            route = .signInNotKept
            return
        }
        // Nothing a push opened before this sign-in, after the last account was left, is kept.
        pushOpened = nil
        began()
        devices?.signedIn()
        await readAccount()
    }

    private func readAccount() async {
        let asked = epoch
        let answer: Result<Account, APIFailure>
        do {
            answer = .success(try await accounts.me())
        } catch {
            answer = .failure(error)
        }
        guard epoch == asked else { return }
        switch answer {
        case .success(let account):
            await show(account)
        case .failure(.signedOut):
            await endedByServer()
        case .failure(let failure):
            route = .failed(failure == .network ? .network : .other)
        }
    }

    private static func isComplete(_ account: Account) -> Bool {
        account.ageConfirmed && account.displayName != nil
    }

    private func show(_ account: Account) async {
        // A held link is this account's once it shows, if it was opened before any account showed,
        // and one held for another account is let go (the contract's `MyInvitationState`: purged
        // at an account switch).
        if let held = pendingInvitation {
            if let owner = held.accountID {
                if owner != account.id { pendingInvitation = nil }
            } else {
                pendingInvitation = HeldInvitation(token: held.token, accountID: account.id)
            }
        }
        // Create a club the same way.
        if let owner = createHeld?.accountID, owner != account.id {
            createHeld = nil
        } else if createHeld != nil {
            createHeld = HeldCreate(accountID: account.id)
        }
        guard Self.isComplete(account) else {
            self.account = nil
            // Nothing of a club while the account is incomplete: a shown invitation is held again,
            // in memory, until the tabs show, and a held push opens nothing, as on the profile.
            if let shown = setAsideInvitations() { pendingInvitation = shown }
            if heldPush != nil { pushOpened = PushOpened(club: .notOpened) }
            heldPush = nil
            pushedDay = nil
            if let profile {
                profile.refresh(account)
            } else {
                let asked = epoch
                profile = ProfileModel(
                    account: account, accounts: accounts, makeKey: makeKey,
                    saved: { [weak self] account in
                        guard let self, self.epoch == asked else { return }
                        await self.show(account)
                    },
                    signedOut: { [weak self] in
                        guard let self, self.epoch == asked else { return }
                        await self.endedByServer()
                    })
            }
            route = account.ageConfirmed ? .profile : .confirmAge
            return
        }
        // Create a club opens G01-create as the tabs first show, unless a link is held, which a
        // newer intent replaced it with.
        createsClubOnArrival = createHeld != nil && pendingInvitation == nil
        createHeld = nil
        signIn = nil
        profile = nil
        self.account = account
        route = .tabs
        devices?.accountReady()
        let asked = epoch
        await loadClubs()
        // A held link, presented after the list's read: one for another account went above.
        guard epoch == asked, route == .tabs, let held = pendingInvitation else { return }
        pendingInvitation = nil
        await present(held.token, for: account)
    }
}
