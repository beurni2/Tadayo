import Foundation

/// The APNs environment a registration names (the contract's `apns_environment`). Every build
/// goes through TestFlight, so the app sends `production` (the api lane's
/// `docs/plans/api-b2-spike-push.md` section 0).
public enum APNsEnvironment: String, Sendable, Equatable {
    case sandbox
    case production
}

/// A registration as the server stored it (the contract's `DeviceRegistration`): its environment,
/// its zone and when it was registered by the server's clock, never the token or the secret
/// (T55).
public struct DeviceRegistration: Sendable, Equatable {
    public let environment: APNsEnvironment
    public let timezone: String
    public let registeredAt: Date

    public init(environment: APNsEnvironment, timezone: String, registeredAt: Date) {
        self.environment = environment
        self.timezone = timezone
        self.registeredAt = registeredAt
    }
}

/// The two device calls, as `TadayoAPI` makes them (`docs/plans/ios-b2-spike-push.md` section
/// 1.1). `registerDevice` (`PUT /v1/devices/current`): 200 the registration; 400 `refused`; 401
/// `signedOut`; 403 `profileIncomplete`; 404 `notFound`, the neutral answer to a sign-in that has
/// ended; 429 and 5xx `unavailable`. `removeDevice` (`POST /v1/device-removals`, no session):
/// returns on 204; 404 `notFound`, which also ends the removal; 400 `refused`; 429 `unavailable`.
public protocol DeviceService: Sendable {
    func registerDevice(
        token: String, environment: APNsEnvironment, timezone: String, secret: RemovalSecret
    ) async throws(APIFailure) -> DeviceRegistration
    func removeDevice(_ secret: RemovalSecret) async throws(APIFailure)
}

/// What the device keeps for its registrations, in one keychain item (`KeychainDeviceKeys`): the
/// current sign-in's secret, with whether its registering has ended, and the secrets of earlier
/// sign-ins whose removals haven't ended ((c), (d)). Nothing else: no token, no account, no zone.
public struct DeviceKeyring: Sendable, Equatable, Codable {
    public struct Current: Sendable, Equatable, Codable {
        public var secret: RemovalSecret
        /// A `registerDevice` of this sign-in answered `NOT_FOUND`: nothing more is sent for it
        /// ((e)).
        public var ended: Bool

        public init(secret: RemovalSecret, ended: Bool = false) {
            self.secret = secret
            self.ended = ended
        }
    }

    public var current: Current?
    public var pending: [RemovalSecret]

    public init(current: Current? = nil, pending: [RemovalSecret] = []) {
        self.current = current
        self.pending = pending
    }

    /// What can be read of a kept keyring that doesn't decode whole (a field missing or of
    /// another type, a secret misshapen): every secret still in the contract's shape, so a
    /// pending removal isn't lost with the rest. A current secret whose ended flag can't be read
    /// is taken as not ended. Nil for data that isn't a JSON object.
    public init?(salvaging data: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        func secret(_ value: Any?) -> RemovalSecret? {
            (value as? String).flatMap(RemovalSecret.init)
        }
        let current = (object["current"] as? [String: Any]).flatMap { fields in
            secret(fields["secret"]).map {
                Current(secret: $0, ended: fields["ended"] as? Bool ?? false)
            }
        }
        self.init(current: current, pending: (object["pending"] as? [Any] ?? []).compactMap(secret))
    }
}

/// Where the keyring is kept. `load` gives an empty keyring when none is kept, and throws only
/// when the store refuses the read just now (before the first unlock, say).
public protocol DeviceKeyStore: Sendable {
    func load() throws -> DeviceKeyring
    func save(_ keyring: DeviceKeyring) throws
}

/// A `DeviceKeyStore` in memory only: the UI tests' graph and the tests' default.
public final class InMemoryDeviceKeys: DeviceKeyStore, @unchecked Sendable {
    private let lock = NSLock()
    private var keyring: DeviceKeyring

    public init(_ keyring: DeviceKeyring = DeviceKeyring()) {
        self.keyring = keyring
    }

    public func load() throws -> DeviceKeyring { lock.withLock { keyring } }
    public func save(_ keyring: DeviceKeyring) throws { lock.withLock { self.keyring = keyring } }
}
