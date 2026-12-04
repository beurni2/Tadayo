import Foundation
import Observation

/// This device's registration for pushes, sign-in by sign-in (`docs/plans/ios-b2-spike-push.md`
/// section 1; `docs/TECH-DESIGN.md` section 6 (a) to (e); the rules agreed with the api lane, its
/// `docs/plans/api-b2-spike-push.md` section 0). The root tells it when a sign-in begins, resumes
/// or ends and when the account is complete; the app hands it iOS's token and each return to the
/// foreground.
///
/// - Each sign-in gets a new `RemovalSecret`, written to the keychain before anything sends it; a
///   sign-in whose secret couldn't be written registers nothing, since its registration could
///   never be removed ((c)).
/// - `registerDevice` goes once the account is complete, a token has come, the sign-in's
///   registering hasn't ended, and no earlier sign-in's removal is pending: the server can't tell
///   which of two sign-ins on one phone came first, so the later one waits ((e)). It goes again
///   for another token or another zone, never twice for the same in one launch.
/// - When the session ends, a registration in flight is cancelled and the secret becomes a
///   pending removal before the session is signed out. Until it has been and the connections are
///   made again, nothing is sent, not by a wake nor by the timer; then every pending removal goes
///   at once over the new connections, one still in flight over the old ones sent again, and at
///   each launch, sign-in and wake after that, until a 204 or a `NOT_FOUND` ends it, waiting a
///   delay that doubles after each failure ((c), (d); T11).
/// - Nothing is written until the keyring has been read, so a read refused for a moment never
///   writes an empty keyring over pending secrets.
@MainActor @Observable public final class DeviceRegistrar {
    /// Where the registration stands, for the Lab's Push (S4) page.
    public enum Status: Sendable, Equatable {
        /// No session.
        case noSignIn
        /// The keychain refused the keyring's read, or the sign-in's secret couldn't be written:
        /// nothing registers until it can.
        case keychainUnavailable
        /// The account's age or name isn't given yet: the server registers only a complete one
        /// (FQ69).
        case waitingForAccount
        /// iOS hasn't given a token: notifications aren't allowed, or haven't been asked for.
        case waitingForToken
        /// Registered earlier in this launch, then notifications were turned off: the token is
        /// let go and nothing registers again until iOS gives one, but the registration stays at
        /// the server until the sign-in ends.
        case withdrawn
        /// An earlier sign-in's removal hasn't ended.
        case waitingForRemovals
        case registering
        /// Registered: the server's record, as it answered.
        case registered(DeviceRegistration)
        /// A `registerDevice` answered `NOT_FOUND`: this sign-in has ended at the server, and
        /// nothing more is sent for it ((e)) but its secret's removal.
        case ended
        /// The server said the session ended (`signedOut`), or refused the request (`refused`):
        /// nothing more in this launch for this sign-in.
        case stopped(APIFailure)
        /// No answer, or a busy server: sent again after a delay.
        case retrying
    }

    public private(set) var status = Status.noSignIn
    /// How many removals haven't ended: earlier sign-ins', and this one's after its registration
    /// answered `NOT_FOUND`.
    public private(set) var pendingRemovals = 0

    let service: any DeviceService
    let keys: any DeviceKeyStore
    let environment: APNsEnvironment
    let zone: @Sendable () -> String
    let now: @Sendable () -> ContinuousClock.Instant
    let sleep: @Sendable (ContinuousClock.Instant) async throws -> Void
    let makeSecret: @Sendable () -> RemovalSecret

    /// The keyring as last read or changed; nil until a read has succeeded.
    private var keyring: DeviceKeyring?
    /// The keyring in memory hasn't been written yet.
    private var unsaved = false
    /// Whatever current secret the keyring holds belongs to a sign-in that has ended: it becomes
    /// a pending removal at the next read that succeeds.
    private var stale = false
    /// A session is kept, and its account is complete.
    private var hasSession = false
    private var isAccountReady = false
    /// The token iOS gave last, in hex. Held in memory only, never logged (T52).
    private var token: String?
    /// What this launch registered last, for this sign-in.
    private var registered: (token: String, zone: String, secret: RemovalSecret)?
    private var lastRegistration: DeviceRegistration?
    /// Why registering stopped for this sign-in in this launch, if it did.
    private var halt: APIFailure?
    /// Between `signingOut` and `signedOut`: nothing is sent over the connections being left.
    private var leaving = false
    /// Numbers each registration and removal sent, so the answer of one cancelled at a logout
    /// changes nothing.
    private var runs = 0
    /// The registration in flight, for the secret it sends.
    private var registering: (run: Int, task: Task<Void, Never>, secret: RemovalSecret)?
    /// The registration's failures in a row, and when it may go again.
    private var registerRetry: Retry?
    /// Each pending removal's attempt in flight, and its failures in a row with when it may go
    /// again.
    private var removing: [RemovalSecret: (run: Int, task: Task<Void, Never>)] = [:]
    private var removalRetries: [RemovalSecret: Retry] = [:]
    /// Attempts cancelled at a logout that haven't ended yet, each until its answer comes.
    private var leftBehind: [Int: Task<Void, Never>] = [:]
    /// Wakes the registrar when the earliest delay has passed, while the app runs.
    private var timer: Task<Void, Never>?

    private struct Retry {
        var failures: Int
        var notBefore: ContinuousClock.Instant
    }

    public init(
        service: any DeviceService, keys: any DeviceKeyStore,
        environment: APNsEnvironment = .production,
        zone: @escaping @Sendable () -> String = { TimeZone.autoupdatingCurrent.identifier },
        now: @escaping @Sendable () -> ContinuousClock.Instant = { .now },
        sleep: @escaping @Sendable (ContinuousClock.Instant) async throws -> Void = {
            try await Task.sleep(until: $0, clock: .continuous)
        },
        makeSecret: @escaping @Sendable () -> RemovalSecret = { RemovalSecret.make() }
    ) {
        self.service = service
        self.keys = keys
        self.environment = environment
        self.zone = zone
        self.now = now
        self.sleep = sleep
        self.makeSecret = makeSecret
    }

    // MARK: The root's events

    /// A launch found no session: a secret kept for a sign-in that ended out of sight becomes a
    /// pending removal, and every pending removal is sent at once.
    public func noSession() {
        endSignIn()
        settle(force: true)
    }

    /// A launch found a session: its secret is kept, or made if none is, and any pending removal
    /// is sent at once.
    public func resumed() {
        hasSession = true
        settle(force: true)
    }

    /// A verified code's session was kept: a new sign-in, with a new secret. Any earlier
    /// sign-in's secret becomes a pending removal, and every pending removal is sent at once.
    public func signedIn() {
        endSignIn()
        hasSession = true
        settle(force: true)
    }

    /// The account is complete and the tabs show: the server will register it.
    public func accountReady() {
        guard hasSession else { return }
        isAccountReady = true
        settle()
    }

    /// The session is ending, before it is signed out: a registration in flight is cancelled and
    /// the secret becomes a pending removal, written, and not yet sent. Until `signedOut`, nothing
    /// is sent.
    public func signingOut() {
        endSignIn()
        leaving = true
        settle()
    }

    /// The session has been signed out and the connections made again (T11): every pending
    /// removal goes at once, a removal still in flight over the old connections sent again.
    public func signedOut() {
        leaving = false
        for attempt in removing.values { leaveBehind(run: attempt.run, task: attempt.task) }
        removing = [:]
        settle(force: true)
    }

    /// iOS no longer allows notifications: the token is let go, and nothing registers until iOS
    /// gives one again. A registration already made stays until the sign-in ends.
    public func tokenWithdrawn() {
        token = nil
        refresh()
    }

    // MARK: iOS's events

    /// iOS's device token, as hex.
    public func received(token: String) {
        self.token = token
        settle()
    }

    /// The app is back in the foreground: removals and a registration past their delay go again,
    /// and a change of zone registers again (T37).
    public func woke() {
        settle()
    }

    // MARK: The work

    private func endSignIn() {
        hasSession = false
        isAccountReady = false
        stale = true
        halt = nil
        registered = nil
        lastRegistration = nil
        registerRetry = nil
        if let registering { leaveBehind(run: registering.run, task: registering.task) }
        registering = nil
    }

    /// Cancels an attempt, kept until its answer comes, which then changes nothing.
    private func leaveBehind(run: Int, task: Task<Void, Never>) {
        task.cancel()
        leftBehind[run] = task
    }

    /// Brings the keyring up to date, writes it, then, unless the session is being left, sends
    /// what is due: the pending removals (all of them with `force`, else those past their delay)
    /// and the registration.
    private func settle(force: Bool = false) {
        defer { refresh() }
        guard var ring = readKeyring() else { return }
        let before = ring
        if stale {
            if let current = ring.current, !ring.pending.contains(current.secret) {
                ring.pending.append(current.secret)
            }
            ring.current = nil
            stale = false
        }
        if hasSession, ring.current == nil {
            ring.current = DeviceKeyring.Current(secret: makeSecret())
        }
        if ring != before || unsaved { write(ring) }
        guard !leaving else { return }
        sendRemovals(force: force)
        registerIfDue()
    }

    private func readKeyring() -> DeviceKeyring? {
        if let keyring { return keyring }
        guard let read = try? keys.load() else { return nil }
        keyring = read
        return read
    }

    private func write(_ ring: DeviceKeyring) {
        keyring = ring
        do {
            try keys.save(ring)
            unsaved = false
        } catch {
            unsaved = true
        }
    }

    private func sendRemovals(force: Bool) {
        guard let ring = keyring else { return }
        for secret in ring.pending where removing[secret] == nil {
            if !force, let retry = removalRetries[secret], now() < retry.notBefore { continue }
            runs += 1
            let run = runs
            let task = Task { [weak self, service] in
                let result: Result<Void, APIFailure>
                do throws(APIFailure) {
                    try await service.removeDevice(secret)
                    result = .success(())
                } catch {
                    result = .failure(error)
                }
                self?.removalEnded(secret, run: run, result)
            }
            removing[secret] = (run, task)
        }
    }

    private func removalEnded(
        _ secret: RemovalSecret, run: Int, _ result: Result<Void, APIFailure>
    ) {
        leftBehind[run] = nil
        // An attempt cancelled at a logout, and sent again since, changes nothing.
        guard removing[secret]?.run == run else { return }
        removing[secret] = nil
        switch result {
        case .success, .failure(.notFound):
            // Ended ((d)): sent no more, and its secret deleted.
            removalRetries[secret] = nil
            if var ring = keyring, ring.pending.contains(secret) {
                ring.pending.removeAll { $0 == secret }
                write(ring)
            }
            registerIfDue()
        case .failure:
            let failures = (removalRetries[secret]?.failures ?? 0) + 1
            removalRetries[secret] = Retry(
                failures: failures, notBefore: now() + Self.delay(after: failures))
        }
        refresh()
    }

    private func registerIfDue() {
        guard hasSession, isAccountReady, halt == nil, registering == nil, let token, !unsaved,
            let ring = keyring, ring.pending.isEmpty, let current = ring.current, !current.ended
        else { return }
        let zone = zone()
        if let registered, registered.token == token, registered.zone == zone,
            registered.secret == current.secret
        {
            return
        }
        if let registerRetry, now() < registerRetry.notBefore { return }
        let secret = current.secret
        runs += 1
        let run = runs
        let task = Task { [weak self, service, environment] in
            let result: Result<DeviceRegistration, APIFailure>
            do throws(APIFailure) {
                result = .success(
                    try await service.registerDevice(
                        token: token, environment: environment, timezone: zone, secret: secret))
            } catch {
                result = .failure(error)
            }
            self?.registerEnded(run: run, secret: secret, token: token, zone: zone, result)
        }
        registering = (run, task, secret)
    }

    private func registerEnded(
        run: Int, secret: RemovalSecret, token: String, zone: String,
        _ result: Result<DeviceRegistration, APIFailure>
    ) {
        leftBehind[run] = nil
        // A registration cancelled at a logout, or of a sign-in no longer current, changes
        // nothing here.
        guard registering?.run == run else { return }
        registering = nil
        guard keyring?.current?.secret == secret else {
            registerIfDue()
            return refresh()
        }
        switch result {
        case .success(let registration):
            registered = (token, zone, secret)
            lastRegistration = registration
            registerRetry = nil
        case .failure(.notFound):
            // Registering has ended for this sign-in ((e)), and its secret goes as a removal too:
            // it ends on `NOT_FOUND` when the sign-in has ended at the server, and if failed writes
            // left an earlier account's secret current, that account's registration ends with it
            // rather than keep its pushes coming to this phone.
            if var ring = keyring {
                ring.current?.ended = true
                if !ring.pending.contains(secret) { ring.pending.append(secret) }
                write(ring)
            }
            if !leaving { sendRemovals(force: false) }
        case .failure(.profileIncomplete):
            isAccountReady = false
        case .failure(.network), .failure(.unavailable), .failure(.unreadable):
            let failures = (registerRetry?.failures ?? 0) + 1
            registerRetry = Retry(
                failures: failures, notBefore: now() + Self.delay(after: failures))
        case .failure(.signedOut):
            halt = .signedOut
        case .failure:
            halt = .refused
        }
        registerIfDue()
        refresh()
    }

    /// 5 seconds after the first failure, doubling, to at most 5 minutes.
    static func delay(after failures: Int) -> Duration {
        .seconds(min(300, 5 << min(max(failures - 1, 0), 6)))
    }

    /// The status and the timer, after any change.
    private func refresh() {
        pendingRemovals = keyring?.pending.count ?? 0
        status = currentStatus()
        scheduleWake()
    }

    private func currentStatus() -> Status {
        guard let ring = keyring else { return .keychainUnavailable }
        guard hasSession else { return .noSignIn }
        if unsaved { return .keychainUnavailable }
        if ring.current?.ended == true { return .ended }
        if let halt { return .stopped(halt) }
        if !isAccountReady { return .waitingForAccount }
        if token == nil { return registered == nil ? .waitingForToken : .withdrawn }
        if !ring.pending.isEmpty { return .waitingForRemovals }
        if registering != nil { return .registering }
        if registerRetry != nil { return .retrying }
        if let lastRegistration, registered != nil { return .registered(lastRegistration) }
        return .registering
    }

    /// Wakes the registrar once the earliest delay still to come, of a pending removal or of the
    /// registration, has passed, so one that failed while the app stays open goes again. A delay
    /// already past waits for the next event: whatever holds it back (a removal, the token) comes
    /// with one. While the session is being left, nothing is scheduled: `signedOut` sends it all.
    private func scheduleWake() {
        var times = removalRetries.filter { removing[$0.key] == nil }.map(\.value.notBefore)
        if registering == nil, let registerRetry { times.append(registerRetry.notBefore) }
        let now = now()
        let due = times.filter { $0 > now }.min()
        timer?.cancel()
        timer = nil
        guard !leaving, let due else { return }
        timer = Task { [weak self, sleep] in
            do {
                try await sleep(due)
            } catch {
                return
            }
            self?.settle()
        }
    }

    /// What is in flight, for the tests: a registration, removals, and attempts cancelled at a
    /// logout that haven't answered yet.
    var inFlight: (registering: Bool, removals: Int, cancelled: Int) {
        (registering != nil, removing.count, leftBehind.count)
    }

    /// Waits until nothing is in flight, nor cancelled at a logout and still running: for the
    /// tests. It looks again each millisecond, suspending in between, and stops when its task is
    /// cancelled, so a test's time limit ends a wait that would never end.
    func idle() async {
        while registering != nil || !removing.isEmpty || !leftBehind.isEmpty {
            do {
                try await Task.sleep(for: .milliseconds(1))
            } catch {
                return
            }
        }
    }
}
