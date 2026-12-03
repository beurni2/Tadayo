import Foundation
import HTTPTypes
import OpenAPIRuntime
import TadayoCore
import Testing

@testable import TadayoAPI

/// The drop calls a photo's add makes (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 3),
/// each against the contract's own examples: the path, the method, the key and the body sent;
/// each documented answer mapped; a closed day's next date kept only when it's the same person's
/// (T4); only `createDrop`'s 201 for the day asked for is Added (T20); one key for every retry
/// (T19).
@Suite struct DropCallsTests {
    // Tuesday 10 November 2026, 2:41 PM UTC, as the device's clock reads it.
    let start = Date(timeIntervalSince1970: 1_794_328_860)
    let day = "occ_sp_debby_2026_11_13"

    func api(_ transport: CannedTransport, auth: RefreshingAuth = RefreshingAuth())
        -> TadayoAPIClient
    {
        TadayoAPIClient.testing(transport, auth: auth, at: start)
    }

    func created(_ name: String) -> CannedTransport.Answer { .json(201, example: name) }

    func instant(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

    func header(_ sent: CannedTransport.Sent?) -> String? {
        sent?.request.headerFields[HTTPField.Name("Idempotency-Key")!]
    }

    // The contract's `createDrop` 409 examples, copied whole.
    static let occurrenceClosed =
        ##"{"code":"OCCURRENCE_CLOSED","target":{"id":"occ_sp_debby_2026_11_06","club_id":"club_sunday_people","star":{"membership_id":"mem_sp_debby","display_name":"Debby","avatar_version":"av_debby_1"},"local_date":"2026-11-06","reveal_at":"2026-11-06T12:00:00Z","close_at":"2026-11-07T06:00:00Z","phase":"open"},"next_target":{"id":"occ_sp_debby_2026_11_13","club_id":"club_sunday_people","star":{"membership_id":"mem_sp_debby","display_name":"Debby","avatar_version":"av_debby_1"},"local_date":"2026-11-13","reveal_at":"2026-11-13T12:00:00Z","close_at":"2026-11-14T06:00:00Z","phase":"collecting"}}"##
    static let quotaFull =
        ##"{"code":"QUOTA_FULL","target":{"id":"occ_sp_debby_2026_11_13","club_id":"club_sunday_people","star":{"membership_id":"mem_sp_debby","display_name":"Debby","avatar_version":"av_debby_1"},"local_date":"2026-11-13","reveal_at":"2026-11-13T12:00:00Z","close_at":"2026-11-14T06:00:00Z","phase":"collecting"},"next_target":{"id":"occ_sp_debby_2026_11_20","club_id":"club_sunday_people","star":{"membership_id":"mem_sp_debby","display_name":"Debby","avatar_version":"av_debby_1"},"local_date":"2026-11-20","reveal_at":"2026-11-20T12:00:00Z","close_at":"2026-11-21T06:00:00Z","phase":"collecting"},"allowance":{"added":3,"reserved":0,"limit":3,"photo_added":2,"photo_reserved":0,"photo_limit":2,"external_added":1,"external_reserved":0,"external_limit":1,"is_star":false}}"##

    // MARK: Each call as the contract has it

    @Test func reservingHoldsAPhotosSlotInTheDayAskedFor() async throws {
        let transport = CannedTransport([created("createReservation.held")])
        let key = IdempotencyKey.make(at: start.addingTimeInterval(-60))
        let reservation = try await api(transport).reservePhoto(in: day, key: key)
        #expect(reservation == "rsv_ben_2")
        let sent = transport.sent.first
        #expect(sent?.request.method == .post)
        #expect(sent?.request.path == "/v1/occurrences/occ_sp_debby_2026_11_13/reservations")
        #expect(header(sent) == key.description)
        #expect(sent?.json as NSDictionary? == ["media_class": "photo"])
    }

    @Test func anUploadIsSignedForItsReservationAndUsedExactlyAsSigned() async throws {
        let transport = CannedTransport([created("createUpload.pending")])
        let key = IdempotencyKey.make(at: start.addingTimeInterval(-60))
        let upload = try await api(transport).createPhotoUpload(
            reservationID: "rsv_ben_2", contentType: "image/jpeg", byteSize: 2_400_000, key: key)
        let sent = transport.sent.first
        #expect(sent?.request.method == .post)
        #expect(sent?.request.path == "/v1/uploads")
        #expect(header(sent) == key.description)
        #expect(
            sent?.json as NSDictionary? == [
                "purpose": "drop_photo", "reservation_id": "rsv_ben_2",
                "content_type": "image/jpeg", "byte_size": 2_400_000,
            ])
        #expect(upload.id == "upl_ben_1")
        #expect(
            upload.signed
                == SignedUpload(
                    url: URL(
                        string:
                            "https://dev-project.supabase.co/storage/v1/object/upload/sign/uploads/f3a9c1d2e8b7?token=example"
                    )!,
                    method: "PUT", headers: ["Content-Type": "image/jpeg", "x-upsert": "false"],
                    expiresAt: instant("2026-11-10T16:41:00Z")))
    }

    @Test func aReplayWithNoURLHasNoneAndTheAddGoesOnToComplete() async throws {
        // The stored body replayed under the same key still says pending, but once the bytes are
        // in Storage won't sign again, so it comes without `signed_upload` (the contract's Upload:
        // present only while it's pending). Neither it nor a later state is unreadable.
        let pending = ContractExample.json("createUpload.pending")
        let signedPart = try #require(pending.range(of: #","signed_upload":{"#))
        let landed = String(pending[..<signedPart.lowerBound]) + "}"
        #expect(
            landed
                == #"{"id":"upl_ben_1","purpose":"drop_photo","state":"pending","expires_at":"2026-11-11T14:41:00Z"}"#
        )
        for answer in [landed, ContractExample.json("getUpload.preparing")] {
            let upload = try await api(CannedTransport([.json(201, answer)])).createPhotoUpload(
                reservationID: "rsv_ben_2", contentType: "image/jpeg", byteSize: 10,
                key: .make(at: start))
            #expect(upload == PendingUpload(id: "upl_ben_1", signed: nil), "\(answer)")
        }
    }

    @Test func aTypeThePipelineDoesntTakeIsRefusedUnsent() async {
        let transport = CannedTransport([created("createUpload.pending")])
        await #expect(throws: DropFailure.api(.refused)) {
            try await api(transport).createPhotoUpload(
                reservationID: "rsv_ben_2", contentType: "image/heic", byteSize: 10,
                key: .make(at: start))
        }
        #expect(transport.sent.isEmpty)
    }

    @Test func completingAndReadingAnUploadGiveItsState() async throws {
        let complete = CannedTransport([.json(202, example: "completeUpload.preparing")])
        #expect(try await api(complete).completeUpload("upl_ben_1") == .preparing)
        #expect(complete.sent.first?.request.method == .post)
        #expect(complete.sent.first?.request.path == "/v1/uploads/upl_ben_1/complete")
        #expect(header(complete.sent.first) == nil)
        for (name, state) in [
            ("getUpload.ready", UploadState.ready), ("getUpload.preparing", .preparing),
            ("getUpload.rejected", .rejected),
        ] {
            let read = CannedTransport([.json(200, example: name)])
            #expect(try await api(read).upload("upl_ben_1") == state, "\(name)")
            #expect(read.sent.first?.request.method == .get)
            #expect(read.sent.first?.request.path == "/v1/uploads/upl_ben_1")
            #expect(header(read.sent.first) == nil)
        }
    }

    @Test func theCommitSendsTheReservationThePhotoAndTheCaption() async throws {
        let transport = CannedTransport([created("createDrop.added")])
        let key = IdempotencyKey.make(at: start.addingTimeInterval(-60))
        let drop = try await api(transport).createPhotoDrop(
            in: day, reservationID: "rsv_ben_2", uploadID: "upl_ben_1",
            caption: "Your future living room.", key: key)
        #expect(drop == "drp_ben_13")
        let sent = transport.sent.first
        #expect(sent?.request.method == .post)
        #expect(sent?.request.path == "/v1/occurrences/occ_sp_debby_2026_11_13/drops")
        #expect(header(sent) == key.description)
        #expect(
            sent?.json as NSDictionary? == [
                "reservation_id": "rsv_ben_2",
                "media": ["kind": "photo", "upload_id": "upl_ben_1"],
                "caption": "Your future living room.",
            ])
        // No caption sends none.
        let bare = CannedTransport([created("createDrop.added")])
        _ = try await api(bare).createPhotoDrop(
            in: day, reservationID: "rsv_ben_2", uploadID: "upl_ben_1", caption: nil, key: key)
        #expect(bare.sent.first?.json["caption"] == nil)
    }

    // MARK: Answers that aren't what was asked

    @Test func anAnswerForAnotherDayOrUploadIsUnreadable() async {
        let otherDay = "occ_sp_nina_2026_11_14"
        await #expect(throws: DropFailure.api(.unreadable)) {
            try await api(CannedTransport([created("createReservation.held")]))
                .reservePhoto(in: otherDay, key: .make(at: start))
        }
        await #expect(throws: DropFailure.api(.unreadable)) {
            try await api(CannedTransport([created("createDrop.added")])).createPhotoDrop(
                in: otherDay, reservationID: "rsv_ben_2", uploadID: "upl_ben_1", caption: nil,
                key: .make(at: start))
        }
        await #expect(throws: DropFailure.api(.unreadable)) {
            try await api(CannedTransport([.json(200, example: "getUpload.ready")]))
                .upload("upl_ben_2")
        }
        await #expect(throws: DropFailure.api(.unreadable)) {
            try await api(CannedTransport([.json(202, example: "completeUpload.preparing")]))
                .completeUpload("upl_ben_2")
        }
    }

    @Test func aSignedURLOnlyWhilePendingOrTheAnswerIsUnreadable() async {
        let pending = ContractExample.json("createUpload.pending")
        let signedReady = pending.replacingOccurrences(
            of: #""state":"pending""#, with: #""state":"ready""#)
        let plainHTTP = pending.replacingOccurrences(of: "https://", with: "http://")
        let avatar = pending.replacingOccurrences(of: "drop_photo", with: "avatar")
        for body in [signedReady, plainHTTP, avatar] {
            #expect(body != pending)
            await #expect(throws: DropFailure.api(.unreadable), "\(body)") {
                try await api(CannedTransport([.json(201, body)])).createPhotoUpload(
                    reservationID: "rsv_ben_2", contentType: "image/jpeg", byteSize: 10,
                    key: .make(at: start))
            }
        }
    }

    // MARK: Refusals

    @Test func aClosedDayKeepsTheSamePersonsNextDayOnly() async {
        let next = ShareRosterDay(
            occurrenceID: "occ_sp_debby_2026_11_13",
            localDate: LocalDate(year: 2026, month: 11, day: 13)!)
        for operation in DropOperation.allCases where operation.closes {
            let closed = CannedTransport([.json(409, Self.occurrenceClosed)])
            await #expect(throws: DropFailure.occurrenceClosed(next: next), "\(operation)") {
                try await operation.call(on: api(closed), self)
            }
            // Another person's day is never offered in its place (T4).
            let other = Self.occurrenceClosed.replacingOccurrences(
                of:
                    #""next_target":{"id":"occ_sp_debby_2026_11_13","club_id":"club_sunday_people","star":{"membership_id":"mem_sp_debby""#,
                with:
                    #""next_target":{"id":"occ_sp_nina_2026_11_14","club_id":"club_sunday_people","star":{"membership_id":"mem_sp_nina""#
            )
            #expect(other != Self.occurrenceClosed)
            await #expect(throws: DropFailure.occurrenceClosed(next: nil), "\(operation)") {
                try await operation.call(on: api(CannedTransport([.json(409, other)])), self)
            }
        }
    }

    @Test func eachDocumentedConflictBecomesItsFailureAndAnyOtherIsRefused() async {
        let conflict = { (body: String) in CannedTransport.Answer.json(409, body) }
        let code = { (code: String) in conflict(#"{"code":"\#(code)"}"#) }
        // A full allowance keeps the same person's next day, as a closed day does (T4).
        let next = ShareRosterDay(
            occurrenceID: "occ_sp_debby_2026_11_20",
            localDate: LocalDate(year: 2026, month: 11, day: 20)!)
        let photoLimit = Self.quotaFull.replacingOccurrences(
            of: #""code":"QUOTA_FULL""#, with: #""code":"PHOTO_LIMIT""#)
        let cases: [(DropOperation, CannedTransport.Answer, DropFailure)] = [
            (.reserve, conflict(Self.quotaFull), .quotaFull(next: next)),
            (.reserve, conflict(photoLimit), .photoLimit(next: next)),
            (.reserve, code("PHOTO_LIMIT"), .photoLimit(next: nil)),
            (.reserve, code("EXTERNAL_LIMIT"), .api(.refused)),
            (.reserve, code("MEMBERSHIP_CHANGED"), .api(.membershipChanged)),
            (.reserve, code("IDEMPOTENCY_CONFLICT"), .api(.refused)),
            (.reserve, code("MEDIA_NOT_READY"), .api(.refused)),
            (.createUpload, code("MEMBERSHIP_CHANGED"), .api(.membershipChanged)),
            (.createUpload, conflict(Self.quotaFull), .api(.refused)),
            (.complete, code("MEDIA_NOT_READY"), .mediaNotReady),
            (.complete, code("OCCURRENCE_CLOSED"), .api(.refused)),
            (.commit, code("MEDIA_NOT_READY"), .mediaNotReady),
            (
                .commit, conflict(#"{"code":"DUPLICATE_DROP","existing_drop_id":"drp_ben_13"}"#),
                .duplicate
            ),
            (.commit, conflict(Self.quotaFull), .quotaFull(next: next)),
            (.commit, code("QUOTA_FULL"), .quotaFull(next: nil)),
            (.commit, code("PHOTO_LIMIT"), .photoLimit(next: nil)),
            (.commit, code("MEMBERSHIP_CHANGED"), .api(.membershipChanged)),
            (.commit, code("IDEMPOTENCY_CONFLICT"), .api(.refused)),
            (.commit, code("EXTERNAL_LIMIT"), .api(.refused)),
            (.read, code("MEDIA_NOT_READY"), .api(.refused)),
        ]
        for (operation, answer, failure) in cases {
            await #expect(throws: failure, "\(operation) \(answer)") {
                try await operation.call(on: api(CannedTransport([answer])), self)
            }
        }
    }

    @Test func everyCallMapsTheAnswersItShares() async {
        for operation in DropOperation.allCases {
            let cases: [(CannedTransport.Answer, DropFailure)] = [
                (.json(404, #"{"code":"NOT_FOUND"}"#), .api(.notFound)),
                (.json(403, #"{"code":"PROFILE_INCOMPLETE"}"#), operation.forbids),
                (.json(400, #"{"code":"INVALID_REQUEST","field":"x"}"#), .api(.refused)),
                (
                    .json(429, #"{"code":"RATE_LIMITED"}"#, ["Retry-After": "30"]),
                    .api(.unavailable)
                ),
                (.response(status: 418, body: "", headers: [:]), .api(.refused)),
                (.response(status: 204, body: "", headers: [:]), .api(.unreadable)),
                (.failure, .api(.network)),
            ]
            for (answer, failure) in cases {
                await #expect(throws: failure, "\(operation) \(answer)") {
                    try await operation.call(on: api(CannedTransport([answer])), self)
                }
            }
            for (status, body, headers) in TadayoAPIClientTests.fiveHundreds {
                let watch = BodyWatch()
                let transport = CannedTransport([
                    .watched(status: status, body: body, headers: headers, watch)
                ])
                await #expect(throws: DropFailure.api(.unavailable), "\(operation) \(status)") {
                    try await operation.call(on: api(transport), self)
                }
                #expect(!watch.wasRead, "\(operation) \(status)")
            }
        }
    }

    @Test func aRetriedCommandSendsTheSameKeyAndBodyAndARereadSignsOut() async throws {
        let unauthenticated = CannedTransport.Answer.json(401, #"{"code":"UNAUTHENTICATED"}"#)
        for operation in DropOperation.allCases {
            let refreshed = {
                RefreshingAuth([
                    .success(
                        AuthSession(
                            accessToken: "access-2", refreshToken: "refresh-2",
                            expiresAt: start.addingTimeInterval(7200)))
                ])
            }
            let transport = CannedTransport([unauthenticated, operation.answer])
            let key = IdempotencyKey.make(at: start.addingTimeInterval(-60))
            try await operation.call(on: api(transport, auth: refreshed()), self, key: key)
            #expect(transport.sent.map(\.bearer) == ["Bearer access-1", "Bearer access-2"])
            #expect(
                transport.sent.map(header)
                    == Array(repeating: operation.isCommand ? key.description : nil, count: 2),
                "\(operation)")
            #expect(transport.sent.first?.body == transport.sent.last?.body, "\(operation)")

            let rejected = CannedTransport([unauthenticated, unauthenticated])
            await #expect(throws: DropFailure.api(.signedOut), "\(operation)") {
                try await operation.call(on: api(rejected, auth: refreshed()), self)
            }
        }
    }

    /// Each call once, with the arguments the tests use, so a failure table can name them.
    enum DropOperation: CaseIterable, CustomStringConvertible {
        case reserve, createUpload, complete, read, commit

        var description: String {
            switch self {
            case .reserve: "createReservation"
            case .createUpload: "createUpload"
            case .complete: "completeUpload"
            case .read: "getUpload"
            case .commit: "createDrop"
            }
        }

        /// Its success, from the contract's examples.
        var answer: CannedTransport.Answer {
            switch self {
            case .reserve: .json(201, example: "createReservation.held")
            case .createUpload: .json(201, example: "createUpload.pending")
            case .complete: .json(202, example: "completeUpload.preparing")
            case .read: .json(200, example: "getUpload.ready")
            case .commit: .json(201, example: "createDrop.added")
            }
        }

        var isCommand: Bool { self == .reserve || self == .createUpload || self == .commit }

        /// Whether it documents OCCURRENCE_CLOSED.
        var closes: Bool { self == .reserve || self == .createUpload || self == .commit }

        /// What its 403 PROFILE_INCOMPLETE is: the upload's state reads document no 403.
        var forbids: DropFailure {
            self == .complete || self == .read ? .api(.refused) : .api(.profileIncomplete)
        }

        func call(on api: TadayoAPIClient, _ test: DropCallsTests, key: IdempotencyKey? = nil)
            async throws
        {
            let key = key ?? IdempotencyKey.make(at: test.start)
            switch self {
            case .reserve: _ = try await api.reservePhoto(in: test.day, key: key)
            case .createUpload:
                _ = try await api.createPhotoUpload(
                    reservationID: "rsv_ben_2", contentType: "image/jpeg", byteSize: 2_400_000,
                    key: key)
            case .complete: _ = try await api.completeUpload("upl_ben_1")
            case .read: _ = try await api.upload("upl_ben_1")
            case .commit:
                _ = try await api.createPhotoDrop(
                    in: test.day, reservationID: "rsv_ben_2", uploadID: "upl_ben_1",
                    caption: "Your future living room.", key: key)
            }
        }
    }
}
