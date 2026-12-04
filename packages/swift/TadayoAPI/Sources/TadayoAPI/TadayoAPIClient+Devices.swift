import Foundation
import OpenAPIRuntime
import TadayoCore

/// Spike S4's two device calls (`docs/plans/ios-b2-spike-push.md` section 1.1; TECH-DESIGN
/// section 6 (a) to (e)), read as the other calls are: each answer the contract documents becomes
/// `TadayoCore`'s type or an `APIFailure`, an error answer it doesn't is refused, and a success it
/// doesn't is unreadable. Neither the token nor the secret is ever in a failure (T52): an
/// `APIFailure` carries nothing of the request or the answer.
extension TadayoAPIClient: DeviceService {
    /// `PUT /v1/devices/current`, with the session's token. A registration in another environment
    /// than the one sent doesn't answer what was asked, so it is unreadable. The zone comes back as
    /// the server resolved it, which may be spelled otherwise than the device's (the contract takes
    /// a zone in any case), so it isn't compared.
    public func registerDevice(
        token: String, environment: APNsEnvironment, timezone: String, secret: RemovalSecret
    ) async throws(APIFailure) -> DeviceRegistration {
        let request = Components.Schemas.RegisterDeviceRequest(
            apnsToken: token, apnsEnvironment: environment.contract, timezone: timezone,
            removalSecret: secret.value)
        return try await call { client in
            switch try await client.registerDevice(body: .json(request)) {
            case .ok(let answer):
                let registration = try DeviceRegistration(answer.body.json)
                guard registration.environment == environment else {
                    throw APIFailure.unreadable
                }
                return registration
            case .unauthorized: throw APIFailure.signedOut
            case .forbidden(let answer):
                throw Self.failure(try answer.body.json.code, among: [.profileIncomplete])
            case .notFound(let answer):
                // Only the contract's neutral answer ends this. A 404 with another code is a
                // refusal, as one whose body isn't the contract's already is (`failure(_:)`).
                guard try answer.body.json.code == .notFound else { throw APIFailure.refused }
                throw APIFailure.notFound
            case .tooManyRequests: throw APIFailure.unavailable
            case .badRequest: throw APIFailure.refused
            case .undocumented(let status, _): throw Self.failure(status: status)
            }
        }
    }

    /// `POST /v1/device-removals`, which the contract marks `security: []`: the secret alone
    /// authorizes it, and no session's token goes with it (`BearerMiddleware.publicOperations`).
    /// It returns on 204; the neutral `NOT_FOUND` is `notFound`, which also ends the removal.
    public func removeDevice(_ secret: RemovalSecret) async throws(APIFailure) {
        try await call { client in
            switch try await client.removeDevice(body: .json(.init(removalSecret: secret.value))) {
            case .noContent: return
            case .notFound(let answer):
                // Only the contract's neutral answer ends this. A 404 with another code is a
                // refusal, as one whose body isn't the contract's already is (`failure(_:)`).
                guard try answer.body.json.code == .notFound else { throw APIFailure.refused }
                throw APIFailure.notFound
            case .tooManyRequests: throw APIFailure.unavailable
            case .badRequest: throw APIFailure.refused
            case .undocumented(let status, _): throw Self.failure(status: status)
            }
        }
    }
}

// MARK: The generated types, as TadayoCore's

extension APNsEnvironment {
    var contract: Components.Schemas.RegisterDeviceRequest.ApnsEnvironmentPayload {
        switch self {
        case .sandbox: .sandbox
        case .production: .production
        }
    }
}

extension DeviceRegistration {
    init(_ registration: Components.Schemas.DeviceRegistration) throws(APIFailure) {
        let environment: APNsEnvironment =
            switch registration.apnsEnvironment {
            case .sandbox: .sandbox
            case .production: .production
            }
        self.init(
            environment: environment, timezone: registration.timezone,
            registeredAt: registration.registeredAt)
    }
}
