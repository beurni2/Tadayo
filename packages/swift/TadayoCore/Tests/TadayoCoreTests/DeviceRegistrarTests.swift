import Foundation
import Testing

@testable import TadayoCore

/// A `DeviceService` whose answers come from a script, recording every call in order. With no
/// answer left, a call succeeds. While `holdsRegistrations` (or `holdsRemovals`), a registration
/// (or a removal) waits until it is let go, or until it is cancelled, which it answers as no
/// answer (as a cancelled request is), unless it `ignoresCancellation`, as a request already at
/// the server does. Each call that saw its task cancelled is recorded in `cancelled`.
final class FakeDevices: DeviceService, @unchecked Sendable {
    enum Call: Hashable {
        case register(token: String, environment: APNsEnvironment, zone: String, RemovalSecret)
        case remove(RemovalSecret)
    }

    private let lock = NSLock()
    private var registerAnswers: [Result<DeviceRegistration, APIFailure>]
    private var removeAnswers: [Result<Void, APIFailure>]
    private var recorded: [Call] = []
    private var cancelledCalls: [Call] = []
    private var holding = false
    private var holdingRemovals = false
    private var ignoring = false
    private var answerBySecret:
        @Sendable (RemovalSecret) -> Result<DeviceRegistration, APIFailure>? = { _ in nil }
    static let registration = DeviceRegistration(
        environment: .production, timezone: "America/New_York",
        registeredAt: Date(timeIntervalSince1970: 1_793_847_600))

    init(
        register: [Result<DeviceRegistration, APIFailure>] = [],
        remove: [Result<Void, APIFailure>] = []
    ) {
        registerAnswers = register
        removeAnswers = remove
    }

    var calls: [Call] { lock.withLock { recorded } }
    var cancelled: [Call] { lock.withLock { cancelledCalls } }
    var holdsRegistrations: Bool {
        get { lock.withLock { holding } }
        set { lock.withLock { holding = newValue } }
    }
    var holdsRemovals: Bool {
        get { lock.withLock { holdingRemovals } }
        set { lock.withLock { holdingRemovals = newValue } }
    }
    var ignoresCancellation: Bool {
        get { lock.withLock { ignoring } }
        set { lock.withLock { ignoring = newValue } }
    }
    /// A registration's answer chosen by its secret, before the script's.
    var registerAnswer: @Sendable (RemovalSecret) -> Result<DeviceRegistration, APIFailure>? {
        get { lock.withLock { answerBySecret } }
        set { lock.withLock { answerBySecret = newValue } }
    }

    func registerDevice(
        token: String, environment: APNsEnvironment, timezone: String, secret: RemovalSecret
    ) async throws(APIFailure) -> DeviceRegistration {
        let call = Call.register(token: token, environment: environment, zone: timezone, secret)
        lock.withLock { recorded.append(call) }
        try await hold(call) { $0.holdsRegistrations }
        return try lock.withLock {
            if let chosen = answerBySecret(secret) { return chosen }
            return registerAnswers.isEmpty
                ? .success(Self.registration) : registerAnswers.removeFirst()
        }.get()
    }

    func removeDevice(_ secret: RemovalSecret) async throws(APIFailure) {
        let call = Call.remove(secret)
        lock.withLock { recorded.append(call) }
        try await hold(call) { $0.holdsRemovals }
        try lock.withLock {
            removeAnswers.isEmpty ? .success(()) : removeAnswers.removeFirst()
        }.get()
    }

    /// Waits while `holds` says so, suspending between looks (in a task of its own, which the
    /// call's cancellation doesn't end), for 20 seconds at most: a call never let go is an issue,
    /// not a hang. A call whose task is cancelled is recorded, and answered at once as no answer,
    /// unless the fake `ignoresCancellation`.
    private func hold(_ call: Call, while holds: (FakeDevices) -> Bool) async throws(APIFailure) {
        let deadline = ContinuousClock.now + .seconds(20)
        while holds(self) {
            if Task.isCancelled, !ignoresCancellation { break }
            guard ContinuousClock.now < deadline else {
                Issue.record("a held call was never let go: \(call)")
                break
            }
            await Task.detached { try? await Task.sleep(for: .milliseconds(1)) }.value
        }
        guard Task.isCancelled else { return }
        lock.withLock { cancelledCalls.append(call) }
        if !ignoresCancellation { throw .network }
    }
}

/// A `DeviceKeyStore` that can refuse its reads or its writes, counting the writes.
final class FlakyDeviceKeys: DeviceKeyStore, @unchecked Sendable {
    struct Refused: Error {}
    private let lock = NSLock()
    private var stored: DeviceKeyring
    private var loadsRefused = false
    private var savesRefused = false
    private var writes = 0

    init(_ keyring: DeviceKeyring = DeviceKeyring()) {
        stored = keyring
    }

    var keyring: DeviceKeyring { lock.withLock { stored } }
    var saves: Int { lock.withLock { writes } }
    var refusesLoads: Bool {
        get { lock.withLock { loadsRefused } }
        set { lock.withLock { loadsRefused = newValue } }
    }
    var refusesSaves: Bool {
        get { lock.withLock { savesRefused } }
        set { lock.withLock { savesRefused = newValue } }
    }

    func load() throws -> DeviceKeyring {
        try lock.withLock {
            guard !loadsRefused else { throw Refused() }
            return stored
        }
    }

    func save(_ keyring: DeviceKeyring) throws {
        try lock.withLock {
            guard !savesRefused else { throw Refused() }
            writes += 1
            stored = keyring
        }
    }
}

/// A continuous clock the test moves, whose sleeps end only once it has moved past them, or with
/// `CancellationError` when their task is cancelled. A sleep waits by suspending, never by holding
/// a thread or looking again and again.
final class SteppedClock: @unchecked Sendable {
    private let lock = NSLock()
    private let origin = ContinuousClock.now
    private var offset = Duration.zero
    private var sleepers:
        [UUID: (until: ContinuousClock.Instant, wake: CheckedContinuation<Void, any Error>)] = [:]
    /// Sleeps cancelled before they began to wait.
    private var cancelled: Set<UUID> = []

    var now: ContinuousClock.Instant { lock.withLock { origin + offset } }

    func advance(_ duration: Duration) {
        let due = lock.withLock {
            offset += duration
            let now = origin + offset
            let due = sleepers.filter { $0.value.until <= now }
            for id in due.keys { sleepers[id] = nil }
            return due.values.map(\.wake)
        }
        for wake in due { wake.resume() }
    }

    func sleep(until instant: ContinuousClock.Instant) async throws {
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation {
                (wake: CheckedContinuation<Void, any Error>) in
                let ends: Result<Void, any Error>? = lock.withLock {
                    if cancelled.remove(id) != nil { return .failure(CancellationError()) }
                    if origin + offset >= instant { return .success(()) }
                    sleepers[id] = (instant, wake)
                    return nil
                }
                if let ends { wake.resume(with: ends) }
            }
        } onCancel: {
            let wake = lock.withLock {
                guard let sleeper = sleepers.removeValue(forKey: id) else {
                    cancelled.insert(id)
                    return CheckedContinuation<Void, any Error>?.none
                }
                return sleeper.wake
            }
            wake?.resume(throwing: CancellationError())
        }
    }
}

/// The device's zone, which a test can change.
final class DeviceZone: @unchecked Sendable {
    private let lock = NSLock()
    private var name = "America/New_York"
    var current: String {
        get { lock.withLock { name } }
        set { lock.withLock { name = newValue } }
    }
}

/// Spike S4's registration (`docs/plans/ios-b2-spike-push.md` sections 1.2 and 1.3; TECH-DESIGN
/// section 6 (a) to (e); the rules agreed with the api lane, `docs/plans/api-b2-spike-push.md`
/// section 0). A registrar that never lets a test's wait end fails at the time limit rather than
/// hang.
@MainActor @Suite(.timeLimit(.minutes(1))) struct DeviceRegistrarTests {
    let token = "a1b2c3d4e5f60718293a4b5c6d7e8f90a1b2c3d4e5f60718293a4b5c6d7e8f90"
    let newer = "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100"

    /// The secret each new sign-in gets, in order: `secret(1)`, `secret(2)`, …
    nonisolated static func secret(_ n: Int) -> RemovalSecret {
        RemovalSecret("secret\(n)" + String(repeating: "x", count: 43))!
    }

    final class Secrets: @unchecked Sendable {
        private let lock = NSLock()
        private var made = 0
        func next() -> RemovalSecret {
            lock.withLock {
                made += 1
                return DeviceRegistrarTests.secret(made)
            }
        }
    }

    func registrar(
        _ service: FakeDevices, keys: any DeviceKeyStore = InMemoryDeviceKeys(),
        clock: SteppedClock = SteppedClock(), zone: DeviceZone = DeviceZone(),
        secrets: Secrets = Secrets()
    ) -> DeviceRegistrar {
        DeviceRegistrar(
            service: service, keys: keys, zone: { zone.current }, now: { clock.now },
            sleep: { try await clock.sleep(until: $0) }, makeSecret: { secrets.next() })
    }

    func register(_ token: String, zone: String = "America/New_York", _ secret: RemovalSecret)
        -> FakeDevices.Call
    {
        .register(token: token, environment: .production, zone: zone, secret)
    }

    /// Waits, suspending, until `condition` holds; after 5 seconds it records an issue and
    /// returns, so a registrar that never gets there fails at once rather than at the time limit.
    func eventually(_ what: String, _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while !condition() {
            guard ContinuousClock.now < deadline else {
                Issue.record("never: \(what)")
                return
            }
            try await Task.sleep(for: .milliseconds(1))
        }
    }

    // MARK: Registering

    @Test func aSignInRegistersOnceTheAccountIsCompleteAndATokenHasCome() async throws {
        let service = FakeDevices()
        let keys = InMemoryDeviceKeys()
        let zone = DeviceZone()
        let registrar = registrar(service, keys: keys, zone: zone)
        registrar.signedIn()
        let first = Self.secret(1)
        // The secret is kept before anything sends it.
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: first)))
        #expect(registrar.status == .waitingForAccount)
        registrar.received(token: token)
        await registrar.idle()
        #expect(service.calls.isEmpty)
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls == [register(token, first)])
        #expect(registrar.status == .registered(FakeDevices.registration))
        // The same token and zone go once in a launch.
        registrar.accountReady()
        registrar.received(token: token)
        registrar.woke()
        await registrar.idle()
        #expect(service.calls.count == 1)
        // Another token from iOS registers again, as does a wake in another zone (T37).
        registrar.received(token: newer)
        await registrar.idle()
        zone.current = "Europe/Paris"
        registrar.woke()
        await registrar.idle()
        #expect(
            service.calls == [
                register(token, first), register(newer, first),
                register(newer, zone: "Europe/Paris", first),
            ])
    }

    @Test func theTokenMayComeAfterTheAccountAndNothingGoesWithoutBoth() async {
        let service = FakeDevices()
        let registrar = registrar(service)
        // No session: neither event registers anything.
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls.isEmpty)
        #expect(registrar.status == .noSignIn)
        registrar.signedIn()
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls == [register(token, Self.secret(1))])
        let second = DeviceRegistrar(service: FakeDevices(), keys: InMemoryDeviceKeys())
        second.resumed()
        second.accountReady()
        #expect(second.status == .waitingForToken)
    }

    @Test func aRelaunchKeepsItsSecretAndOneWithNoneKeptMakesOne() async throws {
        let kept = Self.secret(9)
        let service = FakeDevices()
        let keys = InMemoryDeviceKeys(DeviceKeyring(current: .init(secret: kept)))
        let registrar = registrar(service, keys: keys)
        registrar.resumed()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls == [register(token, kept)])
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: kept)))
        // A sign-in from a build before this one has no secret: one is made and kept.
        let empty = InMemoryDeviceKeys()
        let fresh = self.registrar(FakeDevices(), keys: empty)
        fresh.resumed()
        #expect(try empty.load() == DeviceKeyring(current: .init(secret: Self.secret(1))))
    }

    @Test func notFoundEndsRegisteringForTheSignInAcrossARelaunch() async throws {
        // Its secret goes as a removal once: if it was an earlier account's, kept current by
        // failed writes, that account's registration ends; here the removal ends on NOT_FOUND.
        let service = FakeDevices(register: [.failure(.notFound)], remove: [.failure(.notFound)])
        let keys = InMemoryDeviceKeys()
        let registrar = registrar(service, keys: keys)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(registrar.status == .ended)
        #expect(service.calls == [register(token, Self.secret(1)), .remove(Self.secret(1))])
        #expect(
            try keys.load() == DeviceKeyring(current: .init(secret: Self.secret(1), ended: true)))
        // Never retried: not for a new token, a wake, or the next launch ((e)).
        registrar.received(token: newer)
        registrar.woke()
        await registrar.idle()
        let relaunched = self.registrar(service, keys: keys)
        relaunched.resumed()
        relaunched.received(token: token)
        relaunched.accountReady()
        await relaunched.idle()
        #expect(service.calls == [register(token, Self.secret(1)), .remove(Self.secret(1))])
        #expect(relaunched.status == .ended)
    }

    @Test func aSessionTheServerEndedOrARefusalStopsAndAnIncompleteProfileWaits() async {
        for (answer, status) in [
            (APIFailure.signedOut, DeviceRegistrar.Status.stopped(.signedOut)),
            (.refused, .stopped(.refused)), (.notAllowed, .stopped(.refused)),
        ] {
            let service = FakeDevices(register: [.failure(answer)])
            let registrar = registrar(service)
            registrar.signedIn()
            registrar.received(token: token)
            registrar.accountReady()
            await registrar.idle()
            #expect(registrar.status == status, "\(answer)")
            registrar.received(token: newer)
            registrar.woke()
            await registrar.idle()
            #expect(service.calls.count == 1, "\(answer)")
        }
        let service = FakeDevices(register: [.failure(.profileIncomplete)])
        let registrar = registrar(service)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(registrar.status == .waitingForAccount)
        registrar.woke()
        await registrar.idle()
        #expect(service.calls.count == 1)
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls.count == 2)
        #expect(registrar.status == .registered(FakeDevices.registration))
    }

    @Test func noAnswerIsSentAgainAfterItsDelayAndNotBefore() async {
        for failure in [APIFailure.network, .unavailable, .unreadable] {
            let service = FakeDevices(register: [.failure(failure), .failure(failure)])
            let clock = SteppedClock()
            let registrar = registrar(service, clock: clock)
            registrar.signedIn()
            registrar.received(token: token)
            registrar.accountReady()
            await registrar.idle()
            #expect(registrar.status == .retrying, "\(failure)")
            clock.advance(.seconds(4))
            registrar.woke()
            registrar.received(token: token)
            await registrar.idle()
            #expect(service.calls.count == 1, "\(failure)")
            clock.advance(.seconds(1))
            registrar.woke()
            await registrar.idle()
            #expect(service.calls.count == 2, "\(failure)")
            // The second failure waits 10 seconds.
            clock.advance(.seconds(9))
            registrar.woke()
            await registrar.idle()
            #expect(service.calls.count == 2, "\(failure)")
            clock.advance(.seconds(1))
            registrar.woke()
            await registrar.idle()
            #expect(service.calls.count == 3, "\(failure)")
            #expect(registrar.status == .registered(FakeDevices.registration), "\(failure)")
        }
    }

    @Test func aWithdrawnTokenRegistersNothingUntilIOSGivesOneAgain() async {
        let service = FakeDevices()
        let zone = DeviceZone()
        let registrar = registrar(service, zone: zone)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls.count == 1)
        // Notifications turned off in Settings: a change of zone registers nothing.
        registrar.tokenWithdrawn()
        #expect(registrar.status == .withdrawn)
        zone.current = "Europe/Paris"
        registrar.woke()
        await registrar.idle()
        #expect(service.calls.count == 1)
        // Turned on again: iOS gives the token again, which registers in the new zone.
        registrar.received(token: token)
        await registrar.idle()
        #expect(
            service.calls == [
                register(token, Self.secret(1)),
                register(token, zone: "Europe/Paris", Self.secret(1)),
            ])
        #expect(registrar.status == .registered(FakeDevices.registration))
    }

    @Test func theDelayDoublesFromFiveSecondsToFiveMinutes() {
        #expect(
            (1...9).map { DeviceRegistrar.delay(after: $0) }
                == [5, 10, 20, 40, 80, 160, 300, 300, 300].map { Duration.seconds($0) })
        #expect(DeviceRegistrar.delay(after: 100) == .seconds(300))
    }

    // MARK: The logout

    @Test func theLogoutCancelsARegistrationInFlightAndSendsItsRemovalOnceSignedOut() async throws {
        let service = FakeDevices()
        service.holdsRegistrations = true
        let keys = InMemoryDeviceKeys()
        let registrar = registrar(service, keys: keys)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        try await eventually("a first call") { !service.calls.isEmpty }
        #expect(registrar.status == .registering)
        registrar.signingOut()
        // Kept as a pending removal before the session is signed out, and not yet sent.
        #expect(try keys.load() == DeviceKeyring(pending: [Self.secret(1)]))
        await registrar.idle()
        #expect(service.calls == [register(token, Self.secret(1))])
        #expect(service.cancelled == [register(token, Self.secret(1))])
        #expect(registrar.status == .noSignIn)
        #expect(registrar.pendingRemovals == 1)
        registrar.signedOut()
        await registrar.idle()
        #expect(service.calls == [register(token, Self.secret(1)), .remove(Self.secret(1))])
        // Ended ((d)): its secret is deleted.
        #expect(try keys.load() == DeviceKeyring())
        #expect(registrar.pendingRemovals == 0)
    }

    @Test func nothingGoesBetweenTheLogoutAndTheSignOutThenEveryRemovalGoesAtOnce() async throws {
        // An earlier sign-in's removal failed, and waits out its delay as the logout begins.
        let service = FakeDevices(remove: [.failure(.network)])
        let clock = SteppedClock()
        let keys = InMemoryDeviceKeys(
            DeviceKeyring(current: .init(secret: Self.secret(7)), pending: [Self.secret(6)]))
        let registrar = registrar(service, keys: keys, clock: clock)
        registrar.resumed()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(6))])
        registrar.signingOut()
        // While the session is signed out, over the connections being left, a return to the app
        // sends nothing, not even the new removal, which has no delay to wait out.
        registrar.woke()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(6))])
        #expect(try keys.load() == DeviceKeyring(pending: [Self.secret(6), Self.secret(7)]))
        // Signed out: both go at once, the earlier one before its delay has passed.
        registrar.signedOut()
        await registrar.idle()
        #expect(
            Set(service.calls.dropFirst()) == [.remove(Self.secret(6)), .remove(Self.secret(7))])
        #expect(service.calls.count == 3)
        #expect(try keys.load() == DeviceKeyring())
    }

    @Test func aCancelledRemovalsAnswerLeavesItsReplacementInFlight() async throws {
        // The first attempt, cancelled at the sign-out, answers while the one sent again is still
        // in flight: the replacement stays the one in flight, so a sign-in sends it no third time.
        let service = FakeDevices()
        service.holdsRemovals = true
        let keys = InMemoryDeviceKeys(
            DeviceKeyring(current: .init(secret: Self.secret(7)), pending: [Self.secret(6)]))
        let registrar = registrar(service, keys: keys)
        registrar.resumed()
        try await eventually("the first removal") { !service.calls.isEmpty }
        registrar.signingOut()
        registrar.signedOut()
        try await eventually("the cancelled attempt's answer") {
            registrar.inFlight.cancelled == 0
        }
        #expect(registrar.inFlight.removals == 2)
        registrar.signedIn()
        service.holdsRemovals = false
        await registrar.idle()
        #expect(service.calls.filter { $0 == .remove(Self.secret(6)) }.count == 2)
        #expect(service.calls.count == 3)
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: Self.secret(1))))
    }

    @Test func aSecretKeptTwiceIsRemovedOnceAndNothingWaitsForIt() async throws {
        let service = FakeDevices()
        let keys = InMemoryDeviceKeys(DeviceKeyring(pending: [Self.secret(6), Self.secret(6)]))
        let registrar = registrar(service, keys: keys)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(6)), register(token, Self.secret(1))])
        #expect(registrar.pendingRemovals == 0)
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: Self.secret(1))))
    }

    @Test func aRemovalInFlightAtTheLogoutIsSentAgainOnceSignedOut() async throws {
        // Sent over the connections the logout leaves, its answer may never come: it goes again
        // over the new ones, and the first attempt's answer changes nothing.
        let service = FakeDevices()
        service.holdsRemovals = true
        let keys = InMemoryDeviceKeys(
            DeviceKeyring(current: .init(secret: Self.secret(7)), pending: [Self.secret(6)]))
        let registrar = registrar(service, keys: keys)
        registrar.resumed()
        try await eventually("a first call") { !service.calls.isEmpty }
        registrar.signingOut()
        registrar.signedOut()
        try await eventually("three calls") { service.calls.count >= 3 }
        service.holdsRemovals = false
        await registrar.idle()
        #expect(service.cancelled == [.remove(Self.secret(6))])
        #expect(service.calls.first == .remove(Self.secret(6)))
        #expect(
            Set(service.calls.dropFirst()) == [.remove(Self.secret(6)), .remove(Self.secret(7))])
        #expect(try keys.load() == DeviceKeyring())
        #expect(registrar.pendingRemovals == 0)
    }

    @Test func aRemovalEndsOnTheNeutralNotFoundToo() async throws {
        let service = FakeDevices(remove: [.failure(.notFound)])
        let keys = InMemoryDeviceKeys(DeviceKeyring(pending: [Self.secret(7)]))
        let registrar = registrar(service, keys: keys)
        registrar.noSession()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(7))])
        #expect(try keys.load() == DeviceKeyring())
    }

    @Test func aRemovalThatDoesntEndIsKeptAndSentAgainAfterADoublingDelay() async throws {
        let service = FakeDevices(
            remove: [.failure(.unavailable), .failure(.network), .failure(.refused), .success(())])
        let clock = SteppedClock()
        let keys = InMemoryDeviceKeys(DeviceKeyring(pending: [Self.secret(7)]))
        let registrar = registrar(service, keys: keys, clock: clock)
        registrar.noSession()
        await registrar.idle()
        #expect(service.calls.count == 1)
        #expect(try keys.load().pending == [Self.secret(7)])
        for (waited, calls) in [(4, 1), (1, 2), (9, 2), (1, 3), (19, 3), (1, 4)] {
            clock.advance(.seconds(waited))
            registrar.woke()
            await registrar.idle()
            #expect(service.calls.count == calls, "after \(waited) more seconds")
        }
        #expect(try keys.load() == DeviceKeyring())
    }

    @Test func aLaunchSendsAPendingRemovalAtOnceWhateverItsDelay() async throws {
        let service = FakeDevices(remove: [.failure(.network)])
        let keys = InMemoryDeviceKeys(DeviceKeyring(pending: [Self.secret(7)]))
        let first = registrar(service, keys: keys)
        first.noSession()
        await first.idle()
        let relaunched = registrar(service, keys: keys)
        relaunched.noSession()
        await relaunched.idle()
        #expect(service.calls == [.remove(Self.secret(7)), .remove(Self.secret(7))])
        #expect(try keys.load() == DeviceKeyring())
    }

    @Test func whileTheAppStaysOpenAFailedRemovalGoesAgainAfterItsDelay() async throws {
        let service = FakeDevices(remove: [.failure(.network)])
        let clock = SteppedClock()
        let keys = InMemoryDeviceKeys(DeviceKeyring(pending: [Self.secret(7)]))
        let registrar = registrar(service, keys: keys, clock: clock)
        registrar.noSession()
        await registrar.idle()
        clock.advance(.seconds(5))
        // No wake: the registrar's own timer sends it.
        let deadline = ContinuousClock.now + .seconds(5)
        while service.calls.count < 2, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(1))
        }
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(7)), .remove(Self.secret(7))])
        #expect(try keys.load() == DeviceKeyring())
    }

    @Test func aLaunchWithNoSessionMakesAKeptSecretAPendingRemoval() async throws {
        let service = FakeDevices(remove: [.failure(.unavailable)])
        let keys = InMemoryDeviceKeys(DeviceKeyring(current: .init(secret: Self.secret(7))))
        let registrar = registrar(service, keys: keys)
        registrar.noSession()
        #expect(try keys.load() == DeviceKeyring(pending: [Self.secret(7)]))
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(7))])
        #expect(registrar.pendingRemovals == 1)
    }

    // MARK: One sign-in after another

    @Test func aNewSignInSendsEarlierRemovalsAtOnceAndRegistersOnlyOnceEveryOneHasEnded()
        async throws
    {
        let service = FakeDevices(
            remove: [.failure(.network), .failure(.network), .success(()), .success(())])
        let clock = SteppedClock()
        let keys = InMemoryDeviceKeys(
            DeviceKeyring(pending: [Self.secret(7), Self.secret(8)]))
        let registrar = registrar(service, keys: keys, clock: clock)
        let both: Set<FakeDevices.Call> = [.remove(Self.secret(7)), .remove(Self.secret(8))]
        registrar.noSession()
        await registrar.idle()
        // The two removals go side by side, in either order.
        #expect(Set(service.calls) == both)
        #expect(service.calls.count == 2)
        // Sent again at once at the sign-in, without waiting out their delay.
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(Set(service.calls[2..<4]) == both)
        #expect(Array(service.calls.dropFirst(4)) == [register(token, Self.secret(1))])
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: Self.secret(1))))
    }

    @Test func whileAnEarlierRemovalCantEndNothingRegisters() async throws {
        let service = FakeDevices(remove: [.failure(.network), .failure(.network), .success(())])
        let clock = SteppedClock()
        let keys = InMemoryDeviceKeys(DeviceKeyring(pending: [Self.secret(7)]))
        let registrar = registrar(service, keys: keys, clock: clock)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(registrar.status == .waitingForRemovals)
        clock.advance(.seconds(5))
        registrar.woke()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(7)), .remove(Self.secret(7))])
        #expect(registrar.status == .waitingForRemovals)
        clock.advance(.seconds(10))
        registrar.woke()
        await registrar.idle()
        #expect(service.calls.last == register(token, Self.secret(1)))
        #expect(registrar.status == .registered(FakeDevices.registration))
    }

    @Test func aSignInWhoseEarlierSecretWasNeverRemovedRemovesItFirst() async throws {
        // A session ended out of sight and a new one began before any launch saw no session.
        let service = FakeDevices()
        let keys = InMemoryDeviceKeys(DeviceKeyring(current: .init(secret: Self.secret(7))))
        let registrar = registrar(service, keys: keys)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(7)), register(token, Self.secret(1))])
    }

    @Test func aRegistrationsAnswerThatLandsAfterTheLogoutChangesNothingForTheNextSignIn()
        async throws
    {
        // The first sign-in's registration is already at the server when the logout cancels it:
        // its answer, a NOT_FOUND here, must not end the next sign-in's registering.
        let service = FakeDevices()
        service.registerAnswer = { $0 == Self.secret(1) ? .failure(.notFound) : nil }
        service.holdsRegistrations = true
        service.ignoresCancellation = true
        let keys = InMemoryDeviceKeys()
        let registrar = registrar(service, keys: keys)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        try await eventually("a first call") { !service.calls.isEmpty }
        registrar.signingOut()
        registrar.signedOut()
        registrar.signedIn()
        registrar.accountReady()
        try await eventually("three calls") { service.calls.count >= 3 }
        service.holdsRegistrations = false
        // Waits for the first, cancelled, registration's late answer too.
        await registrar.idle()
        #expect(service.cancelled == [register(token, Self.secret(1))])
        #expect(
            service.calls == [
                register(token, Self.secret(1)), .remove(Self.secret(1)),
                register(token, Self.secret(2)),
            ])
        #expect(try keys.load() == DeviceKeyring(current: .init(secret: Self.secret(2))))
        #expect(registrar.status != .ended)
    }

    // MARK: The keychain

    @Test func aKeyringThatCantBeReadIsNeverWrittenOver() async throws {
        let service = FakeDevices()
        let keys = FlakyDeviceKeys(DeviceKeyring(pending: [Self.secret(7)]))
        keys.refusesLoads = true
        let registrar = registrar(service, keys: keys)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(registrar.status == .keychainUnavailable)
        #expect(service.calls.isEmpty)
        #expect(keys.saves == 0)
        // Once it can be read, the pending removal is kept and sent before anything registers.
        keys.refusesLoads = false
        registrar.woke()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(7)), register(token, Self.secret(1))])
        #expect(keys.keyring == DeviceKeyring(current: .init(secret: Self.secret(1))))
    }

    @Test func aLogoutWhileTheKeyringCantBeReadIsAppliedOnceItCanBe() async throws {
        let service = FakeDevices()
        let keys = FlakyDeviceKeys(DeviceKeyring(current: .init(secret: Self.secret(7))))
        keys.refusesLoads = true
        let registrar = registrar(service, keys: keys)
        registrar.resumed()
        registrar.signingOut()
        registrar.signedOut()
        await registrar.idle()
        #expect(service.calls.isEmpty)
        keys.refusesLoads = false
        registrar.woke()
        await registrar.idle()
        #expect(service.calls == [.remove(Self.secret(7))])
        #expect(keys.keyring == DeviceKeyring())
    }

    @Test func aSecretThatCantBeWrittenRegistersNothingUntilItIs() async throws {
        let service = FakeDevices()
        let keys = FlakyDeviceKeys()
        keys.refusesSaves = true
        let registrar = registrar(service, keys: keys)
        registrar.signedIn()
        registrar.received(token: token)
        registrar.accountReady()
        await registrar.idle()
        #expect(registrar.status == .keychainUnavailable)
        #expect(service.calls.isEmpty)
        keys.refusesSaves = false
        registrar.woke()
        await registrar.idle()
        #expect(keys.keyring == DeviceKeyring(current: .init(secret: Self.secret(1))))
        #expect(service.calls == [register(token, Self.secret(1))])
    }
}
