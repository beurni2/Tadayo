import Foundation
import TadayoAPI
import TadayoCore

/// How the app opened: with its services, with none because it's hosting a test bundle (the
/// snapshot and unit tests touch no keychain and no network, T53), or with none because the build
/// has no Supabase settings (Release, until it gets them: it fails closed).
enum AppLaunch {
    case live(AppGraph)
    case inert
    case unconfigured

    @MainActor static func make(
        info: [String: Any] = Bundle.main.infoDictionary ?? [:],
        process: ProcessInfo = .processInfo
    ) -> AppLaunch {
        #if DEBUG
            // The UI tests launch the app as a person would, with no session kept: a fresh
            // simulator's keychain is empty, but a run before may have left one.
            if process.arguments.contains(UITestLaunch.noSession) {
                let graph = AppGraph.make(info: info, store: InMemorySessionStore())
                return graph.map(AppLaunch.live) ?? .unconfigured
            }
            if process.arguments.contains(UITestLaunch.fakes) {
                return .live(UITestLaunch.fakeGraph())
            }
            if process.arguments.contains(UITestLaunch.hangingSend) {
                return .live(UITestLaunch.fakeGraph(hangingSend: true))
            }
            if process.arguments.contains(UITestLaunch.nameFailsThenHangs) {
                return .live(UITestLaunch.fakeGraph(nameFailsThenHangs: true))
            }
            if process.arguments.contains(UITestLaunch.clubs) {
                return .live(UITestLaunch.fakeGraph(inClubs: true))
            }
            if process.arguments.contains(UITestLaunch.firstDays) {
                return .live(UITestLaunch.fakeGraph(inClubs: true, firstDays: true))
            }
            if process.arguments.contains(UITestLaunch.createAwaitingBen) {
                return .live(UITestLaunch.fakeGraph(awaitingBen: true))
            }
            if process.arguments.contains(UITestLaunch.create) {
                return .live(UITestLaunch.fakeGraph(creating: true))
            }
            if process.arguments.contains(UITestLaunch.invite) {
                return .live(UITestLaunch.fakeGraph(invited: true))
            }
            if process.arguments.contains(UITestLaunch.inviteChanged) {
                return .live(UITestLaunch.fakeGraph(changedListed: true))
            }
            if process.arguments.contains(UITestLaunch.approve) {
                return .live(UITestLaunch.fakeGraph(approving: true))
            }
            if process.arguments.contains(UITestLaunch.propose) {
                return .live(UITestLaunch.fakeGraph(proposing: true))
            }
            if process.arguments.contains(UITestLaunch.inviteLater) {
                return .live(UITestLaunch.fakeGraph(invitingLater: true))
            }
        #endif
        if isHostingTests(process) { return .inert }
        return configured(
            info: info,
            container: FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: KeychainSessionStore.accessGroup))
    }

    /// The app as the build's settings make it, with its session, its invitation links and its
    /// device's removal secrets in the keychain: what an earlier install left of the session and
    /// the links is forgotten first (FQ87, ADR-037), before anything reads them; its removal
    /// secrets are kept, to be sent (`KeychainDeviceKeys`). The tests pass a folder of their own
    /// and services of their own.
    @MainActor static func configured(
        info: [String: Any], container: URL?, service: String = KeychainSessionStore.appService,
        invitationsService: String = KeychainSessionStore.invitationsService,
        devicesService: String = KeychainDeviceKeys.appService
    ) -> AppLaunch {
        guard let store = KeychainSessionStore(info: info, service: service),
            let links = KeychainInvitationLinkVault(info: info, service: invitationsService),
            let keys = KeychainDeviceKeys(info: info, service: devicesService)
        else { return .unconfigured }
        KeychainSessionStore.forgetEarlierInstall(
            markedIn: container, service: service, invitationsService: invitationsService)
        return AppGraph.make(info: info, store: store, links: links, devices: keys)
            .map(AppLaunch.live) ?? .unconfigured
    }

    /// A hosted test bundle: XCTest is loaded into the app's own process.
    static func isHostingTests(_ process: ProcessInfo) -> Bool {
        process.environment["XCTestConfigurationFilePath"] != nil
            || process.environment["XCTestBundlePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }
}

/// The app's services, built once at launch: Supabase Auth and the API over one set of
/// connections, the session in the keychain, the invitation links the account keeps (ADR-037),
/// the device's push registration (spike S4), and the root model that routes by them.
@MainActor struct AppGraph {
    let root: RootModel
    let connections: Connections
    var links = InvitationLinkBook(vault: InMemoryInvitationLinkVault())
    /// The push registration's registrar (`docs/plans/ios-b2-spike-push.md` section 1.2); none in
    /// the UI tests' graphs.
    var devices: DeviceRegistrar?

    /// Nil when the settings are missing or aren't what they must be: the app then makes no call.
    /// Leave sign-in remakes the connections (T11), and the root forgets the invitation links it
    /// was given, the same book as `links` (ADR-037). The root settles the links on each club list
    /// it reads and gives them to the setup lists and Club details it makes. The registrar keeps
    /// its secrets in `keys` and registers, and removes, through the same connections, so a
    /// removal sent after Leave sign-in goes through the remade ones.
    static func make(
        info: [String: Any], store: any SessionStore, connections: Connections = Connections(),
        links vault: any InvitationLinkVault = InMemoryInvitationLinkVault(),
        devices keys: any DeviceKeyStore = InMemoryDeviceKeys()
    ) -> AppGraph? {
        guard let supabase = SupabaseConfiguration(info: info), let api = apiURL(info: info)
        else { return nil }
        let auth = SupabaseAuth(configuration: supabase, transport: connections)
        let session = SessionManager(auth: auth, store: store)
        let accounts = Accounts(serverURL: api, session: session, connections: connections)
        let links = InvitationLinkBook(vault: vault)
        let devices = DeviceRegistrar(service: accounts, keys: keys)
        let root = RootModel(
            session: session, auth: auth, accounts: accounts, clubs: accounts, calendar: accounts,
            selection: DefaultsClubSelection(), links: links,
            left: {
                connections.reset()
                PushCenter.shared.forgetLastPush()
            },
            began: { PushCenter.shared.forgetLastPush() },
            keepRoster: { list, accountID in
                try? ShareContainer.roster?.write(ShareRoster(list: list, accountID: accountID))
            },
            forgetRoster: {
                ShareContainer.forgetAccount()
                ShareFinisher.shared.forget()
            },
            settleRoster: { clubs, accountID in
                ShareContainer.roster?.settle(clubs: clubs, accountID: accountID)
            }, devices: devices)
        ShareFinisher.shared.configure(accounts: accounts)
        return AppGraph(root: root, connections: connections, links: links, devices: devices)
    }
}

/// The connection every request goes through, to Supabase and to the API: one ephemeral
/// `URLSession` (TadayoNetwork's: no cache, no cookies, no credentials), invalidated and made
/// again each time an account is left, so nothing of one account's connections serves the next
/// (T11, Q26). Requests still on their way then are cancelled.
final class Connections: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var session: URLSession
    private let makeSession: @Sendable () -> URLSession

    init(makeSession: @escaping @Sendable () -> URLSession = { TadayoNetwork.session() }) {
        self.makeSession = makeSession
        session = makeSession()
    }

    /// The session requests go through now.
    var current: URLSession { lock.withLock { session } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await URLSessionHTTPTransport(session: current).send(request)
    }

    func reset() {
        let fresh = makeSession()
        let old = lock.withLock {
            let old = session
            session = fresh
            return old
        }
        old.invalidateAndCancel()
    }
}

/// The API, through whichever session `Connections` holds at the time of each call: the
/// account's calls, the club calls, the calendar's, the drop calls that finish an add the share
/// extension left (`ShareFinisher`), and the device calls (spike S4).
struct Accounts: AccountService, ClubService, CalendarService, DropService, DeviceService {
    let serverURL: URL
    let session: SessionManager
    let connections: Connections

    private var client: TadayoAPIClient {
        TadayoAPIClient(serverURL: serverURL, session: session, urlSession: connections.current)
    }

    func me() async throws(APIFailure) -> Account {
        try await client.me()
    }

    func update(_ change: AccountChange, key: IdempotencyKey) async throws(APIFailure) -> Account {
        try await client.update(change, key: key)
    }

    func clubs() async throws(APIFailure) -> ClubList {
        try await client.clubs()
    }

    func createClub(name: String, timezone: TimeZone, key: IdempotencyKey) async throws(APIFailure)
        -> ClubDetail
    {
        try await client.createClub(name: name, timezone: timezone, key: key)
    }

    func club(_ clubID: String) async throws(APIFailure) -> ClubDetail {
        try await client.club(clubID)
    }

    func members(of clubID: String) async throws(APIFailure) -> MemberList {
        try await client.members(of: clubID)
    }

    func schedule(of clubID: String) async throws(APIFailure) -> ClubWeek {
        try await client.schedule(of: clubID)
    }

    func propose(
        _ names: [String], in clubID: String, expectedRosterVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> RosterRevision {
        try await client.propose(
            names, in: clubID, expectedRosterVersion: expectedRosterVersion, key: key)
    }

    func createInvitation(for candidateID: String, in clubID: String, key: IdempotencyKey)
        async throws(APIFailure) -> InvitationLink
    {
        try await client.createInvitation(for: candidateID, in: clubID, key: key)
    }

    func revokeInvitation(_ invitationID: String) async throws(APIFailure) {
        try await client.revokeInvitation(invitationID)
    }

    func removeCandidate(_ candidateID: String) async throws(APIFailure) {
        try await client.removeCandidate(candidateID)
    }

    func rosterRevision(_ revisionID: String) async throws(APIFailure) -> RosterRevision {
        try await client.rosterRevision(revisionID)
    }

    func approve(_ revisionID: String, expectedVersion: Int, key: IdempotencyKey)
        async throws(APIFailure) -> RosterRevision
    {
        try await client.approve(revisionID, expectedVersion: expectedVersion, key: key)
    }

    func decline(_ revisionID: String, expectedVersion: Int, key: IdempotencyKey)
        async throws(APIFailure) -> RosterRevision
    {
        try await client.decline(revisionID, expectedVersion: expectedVersion, key: key)
    }

    func preview(_ token: InvitationToken) async throws(APIFailure) -> InvitationPreview {
        try await client.preview(token)
    }

    func accept(
        _ token: InvitationToken, revisionID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> InvitationAcceptance {
        try await client.accept(
            token, revisionID: revisionID, expectedVersion: expectedVersion, key: key)
    }

    func home(of clubID: String) async throws(APIFailure) -> ClubHome {
        try await client.home(of: clubID)
    }

    func clubSchedule(of clubID: String) async throws(APIFailure) -> ClubSchedule {
        try await client.clubSchedule(of: clubID)
    }

    func choose(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        try await client.choose(
            weekdays, in: proposalID, expectedVersion: expectedVersion, key: key)
    }

    func confirm(
        _ weekdays: [Weekday], in proposalID: String, expectedVersion: Int, key: IdempotencyKey
    ) async throws(APIFailure) -> ScheduleProposal {
        try await client.confirm(
            weekdays, in: proposalID, expectedVersion: expectedVersion, key: key)
    }

    func reservePhoto(in occurrenceID: String, key: IdempotencyKey) async throws(DropFailure)
        -> String
    {
        try await client.reservePhoto(in: occurrenceID, key: key)
    }

    func createPhotoUpload(
        reservationID: String, contentType: String, byteSize: Int, key: IdempotencyKey
    ) async throws(DropFailure) -> PendingUpload {
        try await client.createPhotoUpload(
            reservationID: reservationID, contentType: contentType, byteSize: byteSize, key: key)
    }

    func completeUpload(_ uploadID: String) async throws(DropFailure) -> UploadState {
        try await client.completeUpload(uploadID)
    }

    func upload(_ uploadID: String) async throws(DropFailure) -> UploadState {
        try await client.upload(uploadID)
    }

    func createPhotoDrop(
        in occurrenceID: String, reservationID: String, uploadID: String, caption: String?,
        key: IdempotencyKey
    ) async throws(DropFailure) -> String {
        try await client.createPhotoDrop(
            in: occurrenceID, reservationID: reservationID, uploadID: uploadID, caption: caption,
            key: key)
    }

    func registerDevice(
        token: String, environment: APNsEnvironment, timezone: String, secret: RemovalSecret
    ) async throws(APIFailure) -> DeviceRegistration {
        try await client.registerDevice(
            token: token, environment: environment, timezone: timezone, secret: secret)
    }

    func removeDevice(_ secret: RemovalSecret) async throws(APIFailure) {
        try await client.removeDevice(secret)
    }
}
