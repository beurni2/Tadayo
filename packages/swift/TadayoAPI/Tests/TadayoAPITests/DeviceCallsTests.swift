import Foundation
import HTTPTypes
import OpenAPIRuntime
import TadayoCore
import Testing

@testable import TadayoAPI

/// Spike S4's device calls (`docs/plans/ios-b2-spike-push.md` section 1.1; TECH-DESIGN section 6
/// (a) to (e)) against the contract: the registration with its four fields and the session, the
/// removal with the secret alone and no session, every documented answer mapped, the neutral
/// not-found kept as one answer (T14), and nothing of a token or a secret in a failure (T52).
@Suite struct DeviceCallsTests {
    // Thursday 5 November 2026, 3:00 AM UTC, as the device's clock reads it.
    let start = Date(timeIntervalSince1970: 1_793_847_600)
    let token = String(repeating: "0a1b2c3d", count: 8)
    let secret = RemovalSecret(String(repeating: "Ab9_-", count: 9))!

    func api(_ transport: CannedTransport, auth: RefreshingAuth = RefreshingAuth())
        -> TadayoAPIClient
    {
        TadayoAPIClient.testing(transport, auth: auth, at: start)
    }

    func register(on api: TadayoAPIClient, _ environment: APNsEnvironment = .production)
        async throws(APIFailure) -> DeviceRegistration
    {
        try await api.registerDevice(
            token: token, environment: environment, timezone: "America/New_York", secret: secret)
    }

    @Test func aRegistrationSendsItsFourFieldsWithTheSessionAndReadsWhatWasStored() async throws {
        let transport = CannedTransport([.json(200, example: "registerDevice.registered")])
        let registration = try await register(on: api(transport))
        #expect(
            registration
                == DeviceRegistration(
                    environment: .production, timezone: "America/New_York",
                    registeredAt: try Date("2026-11-09T14:41:00Z", strategy: .iso8601)))
        let sent = try #require(transport.sent.first)
        #expect(transport.sent.count == 1)
        #expect(sent.operationID == "registerDevice")
        #expect(sent.request.method == .put)
        #expect(sent.request.path == "/v1/devices/current")
        #expect(sent.bearer == "Bearer access-1")
        #expect(
            Set(sent.json.keys) == ["apns_token", "apns_environment", "timezone", "removal_secret"])
        #expect(sent.json["apns_token"] as? String == token)
        #expect(sent.json["apns_environment"] as? String == "production")
        #expect(sent.json["timezone"] as? String == "America/New_York")
        #expect(sent.json["removal_secret"] as? String == secret.value)
    }

    @Test func theZoneAsTheServerResolvedItIsKept() async throws {
        let answer =
            #"{"apns_environment":"production","timezone":"America/New_York","registered_at":"2026-11-09T14:41:00Z"}"#
        let registration = try await api(CannedTransport([.json(200, answer)]))
            .registerDevice(
                token: token, environment: .production, timezone: "america/new_york",
                secret: secret)
        #expect(registration.timezone == "America/New_York")
    }

    @Test func aRegistrationThatDoesntAnswerWhatWasSentIsUnreadable() async {
        let answers: [CannedTransport.Answer] = [
            // Another environment than the one sent.
            .json(
                200,
                #"{"apns_environment":"sandbox","timezone":"America/New_York","registered_at":"2026-11-09T14:41:00Z"}"#
            ),
            // Without the time it was stored, or with an environment this build doesn't know.
            .json(200, #"{"apns_environment":"production","timezone":"America/New_York"}"#),
            .json(
                200,
                #"{"apns_environment":"voip","timezone":"America/New_York","registered_at":"2026-11-09T14:41:00Z"}"#
            ),
            // A success the contract doesn't document.
            .response(status: 204, body: "", headers: [:]),
            .json(201, example: "registerDevice.registered"),
        ]
        for answer in answers {
            await #expect(throws: APIFailure.unreadable, "\(answer)") {
                try await register(on: api(CannedTransport([answer])))
            }
        }
        // A sandbox registration answers a sandbox request.
        let sandbox =
            #"{"apns_environment":"sandbox","timezone":"America/New_York","registered_at":"2026-11-09T14:41:00Z"}"#
        await #expect(throws: Never.self) {
            try await register(on: api(CannedTransport([.json(200, sandbox)])), .sandbox)
        }
    }

    @Test func aRegistrationMapsEveryAnswerTheContractDocuments() async throws {
        let cases: [(CannedTransport.Answer, APIFailure)] = [
            (.json(400, #"{"code":"INVALID_REQUEST","field":"timezone"}"#), .refused),
            (.json(403, #"{"code":"PROFILE_INCOMPLETE"}"#), .profileIncomplete),
            (.json(403, #"{"code":"NOT_ALLOWED"}"#), .refused),
            // The neutral answer to a sign-in that has ended, whatever ended it (T14); a 404
            // that isn't the contract's ends nothing: a refusal.
            (.json(404, #"{"code":"NOT_FOUND"}"#), .notFound),
            (.json(404, #"{"code":"NOT_ALLOWED"}"#), .refused),
            (.json(404, #"{"message":"Route not found","statusCode":404}"#), .refused),
            (.response(status: 404, body: "", headers: [:]), .refused),
            (.json(429, #"{"code":"RATE_LIMITED"}"#, ["Retry-After": "30"]), .unavailable),
            (.response(status: 418, body: "", headers: [:]), .refused),
            (.failure, .network),
        ]
        for (answer, failure) in cases {
            await #expect(throws: failure, "\(answer)") {
                try await register(on: api(CannedTransport([answer])))
            }
        }
        for (status, body, headers) in TadayoAPIClientTests.fiveHundreds {
            let watch = BodyWatch()
            let transport = CannedTransport([
                .watched(status: status, body: body, headers: headers, watch)
            ])
            await #expect(throws: APIFailure.unavailable, "\(status)") {
                try await register(on: api(transport))
            }
            #expect(!watch.wasRead, "\(status)")
        }
        // A 401 is answered once with a fresh token; a second ends the session.
        let unauthenticated = CannedTransport.Answer.json(401, #"{"code":"UNAUTHENTICATED"}"#)
        let refreshed = {
            RefreshingAuth([
                .success(
                    AuthSession(
                        accessToken: "access-2", refreshToken: "refresh-2",
                        expiresAt: start.addingTimeInterval(7200)))
            ])
        }
        let again = CannedTransport([
            unauthenticated, .json(200, example: "registerDevice.registered"),
        ])
        _ = try await register(on: api(again, auth: refreshed()))
        #expect(again.sent.map(\.bearer) == ["Bearer access-1", "Bearer access-2"])
        #expect(again.sent.first?.body == again.sent.last?.body)
        let rejected = CannedTransport([unauthenticated, unauthenticated])
        await #expect(throws: APIFailure.signedOut) {
            try await register(on: api(rejected, auth: refreshed()))
        }
    }

    @Test func aRemovalSendsTheSecretAloneWithNoSessionAndEndsAt204() async throws {
        let transport = CannedTransport([.response(status: 204, body: "", headers: [:])])
        try await api(transport).removeDevice(secret)
        let sent = try #require(transport.sent.first)
        #expect(sent.operationID == "removeDevice")
        #expect(sent.request.method == .post)
        #expect(sent.request.path == "/v1/device-removals")
        #expect(sent.bearer == nil)
        #expect(Set(sent.json.keys) == ["removal_secret"])
        #expect(sent.json["removal_secret"] as? String == secret.value)

        // Sent at logout, after the session was deleted: nothing is refreshed or asked for.
        let auth = RefreshingAuth()
        let signedOut = TadayoAPIClient(
            serverURL: URL(string: "https://api-dev.tadayo.app")!,
            session: SessionManager(auth: auth, store: InMemorySessionStore(), now: { start }),
            transport: CannedTransport([.response(status: 204, body: "", headers: [:])]))
        try await signedOut.removeDevice(secret)
        #expect(auth.refreshes == 0)
    }

    @Test func aRemovalMapsEveryAnswerTheContractDocuments() async {
        let cases: [(CannedTransport.Answer, APIFailure)] = [
            // Done before, a token that moved to a later sign-in, or a sign-in that never
            // registered: one answer, which ends the removal as a 204 does. A 404 that isn't the
            // contract's ends nothing: a refusal, sent again after a delay.
            (.json(404, #"{"code":"NOT_FOUND"}"#), .notFound),
            (.json(404, #"{"code":"NOT_ALLOWED"}"#), .refused),
            (.json(404, #"{"message":"Route not found","statusCode":404}"#), .refused),
            (.response(status: 404, body: "", headers: [:]), .refused),
            (.json(400, #"{"code":"INVALID_REQUEST","field":"removal_secret"}"#), .refused),
            (.json(429, #"{"code":"RATE_LIMITED"}"#, ["Retry-After": "30"]), .unavailable),
            // A 401 the contract doesn't document for this call ends no session: it has none.
            (.json(401, #"{"code":"UNAUTHENTICATED"}"#), .refused),
            (.response(status: 418, body: "", headers: [:]), .refused),
            (.json(200, "{}"), .unreadable),
            (.failure, .network),
        ]
        for (answer, failure) in cases {
            let transport = CannedTransport([answer])
            await #expect(throws: failure, "\(answer)") {
                try await api(transport).removeDevice(secret)
            }
            #expect(transport.sent.count == 1, "\(answer): sent once, never again by the client")
        }
        for (status, body, headers) in TadayoAPIClientTests.fiveHundreds {
            let watch = BodyWatch()
            let transport = CannedTransport([
                .watched(status: status, body: body, headers: headers, watch)
            ])
            await #expect(throws: APIFailure.unavailable, "\(status)") {
                try await api(transport).removeDevice(secret)
            }
            #expect(!watch.wasRead, "\(status)")
        }
    }
}
