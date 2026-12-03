import Foundation
import OpenAPIRuntime
import TadayoCore

/// The drop calls a photo's add makes (`docs/plans/ios-b2-spike-share.md` section 0.7), read as
/// the calendar's are (`TadayoAPIClient+Calendar.swift`): each answer the contract documents
/// becomes `TadayoCore`'s value or a `DropFailure`. An error answer it doesn't document, or a code
/// it doesn't list for the operation, is refused; a success it doesn't document, or one that
/// doesn't answer what was asked (another day, another upload, a photo's add answered as a link's,
/// a pending upload with no signed URL or a signed URL for one that isn't pending), is
/// unreadable, since the server may have carried it out, so its retry keeps its key (T19; audit
/// A8). A closed day's `next_target` is kept only when it's the same person's (T4).
extension TadayoAPIClient: DropService {
    public func reservePhoto(in occurrenceID: String, key: IdempotencyKey)
        async throws(DropFailure) -> String
    {
        try await dropCall { client in
            switch try await client.createReservation(
                path: .init(occurrenceId: occurrenceID),
                headers: .init(idempotencyKey: key.description),
                body: .json(.init(mediaClass: .photo)))
            {
            case .created(let answer):
                let reservation = try answer.body.json
                guard reservation.occurrenceId == occurrenceID, reservation.mediaClass == .photo
                else { throw DropFailure.api(.unreadable) }
                return reservation.id
            case .unauthorized: throw DropFailure.api(.signedOut)
            case .forbidden(let answer):
                throw DropFailure.api(
                    Self.failure(try answer.body.json.code, among: [.profileIncomplete]))
            case .notFound: throw DropFailure.api(.notFound)
            case .conflict(let answer):
                throw Self.dropFailure(
                    try answer.body.json,
                    among: [
                        .idempotencyConflict, .occurrenceClosed, .quotaFull, .externalLimit,
                        .photoLimit, .membershipChanged,
                    ])
            case .tooManyRequests: throw DropFailure.api(.unavailable)
            case .badRequest: throw DropFailure.api(.refused)
            case .undocumented(let status, _): throw DropFailure.api(Self.failure(status: status))
            }
        }
    }

    public func createPhotoUpload(
        reservationID: String, contentType: String, byteSize: Int, key: IdempotencyKey
    ) async throws(DropFailure) -> PendingUpload {
        guard let type = Components.Schemas.UploadContentType(rawValue: contentType) else {
            throw .api(.refused)
        }
        return try await dropCall { client in
            switch try await client.createUpload(
                headers: .init(idempotencyKey: key.description),
                body: .json(
                    .dropPhoto(
                        .init(
                            purpose: .dropPhoto, reservationId: reservationID, contentType: type,
                            byteSize: byteSize))))
            {
            case .created(let answer):
                return try PendingUpload(answer.body.json)
            case .unauthorized: throw DropFailure.api(.signedOut)
            case .forbidden(let answer):
                throw DropFailure.api(
                    Self.failure(try answer.body.json.code, among: [.profileIncomplete]))
            case .notFound: throw DropFailure.api(.notFound)
            case .conflict(let answer):
                throw Self.dropFailure(
                    try answer.body.json,
                    among: [.idempotencyConflict, .occurrenceClosed, .membershipChanged])
            case .tooManyRequests: throw DropFailure.api(.unavailable)
            case .badRequest: throw DropFailure.api(.refused)
            case .undocumented(let status, _): throw DropFailure.api(Self.failure(status: status))
            }
        }
    }

    public func completeUpload(_ uploadID: String) async throws(DropFailure) -> UploadState {
        try await dropCall { client in
            switch try await client.completeUpload(path: .init(uploadId: uploadID)) {
            case .accepted(let answer):
                return try UploadState(answer.body.json, answering: uploadID)
            case .unauthorized: throw DropFailure.api(.signedOut)
            case .notFound: throw DropFailure.api(.notFound)
            case .conflict(let answer):
                throw Self.dropFailure(try answer.body.json, among: [.mediaNotReady])
            case .tooManyRequests: throw DropFailure.api(.unavailable)
            case .badRequest: throw DropFailure.api(.refused)
            case .undocumented(let status, _): throw DropFailure.api(Self.failure(status: status))
            }
        }
    }

    public func upload(_ uploadID: String) async throws(DropFailure) -> UploadState {
        try await dropCall { client in
            switch try await client.getUpload(path: .init(uploadId: uploadID)) {
            case .ok(let answer):
                return try UploadState(answer.body.json, answering: uploadID)
            case .unauthorized: throw DropFailure.api(.signedOut)
            case .notFound: throw DropFailure.api(.notFound)
            case .tooManyRequests: throw DropFailure.api(.unavailable)
            case .badRequest: throw DropFailure.api(.refused)
            case .undocumented(let status, _): throw DropFailure.api(Self.failure(status: status))
            }
        }
    }

    public func createPhotoDrop(
        in occurrenceID: String, reservationID: String, uploadID: String, caption: String?,
        key: IdempotencyKey
    ) async throws(DropFailure) -> String {
        try await dropCall { client in
            switch try await client.createDrop(
                path: .init(occurrenceId: occurrenceID),
                headers: .init(idempotencyKey: key.description),
                body: .json(
                    .init(
                        reservationId: reservationID,
                        media: .photo(.init(kind: .photo, uploadId: uploadID)), caption: caption)))
            {
            case .created(let answer):
                let receipt = try answer.body.json
                // Only this answer is Added (T20), and only for the day and the photo asked for.
                guard receipt.occurrence.id == occurrenceID, receipt.mediaClass == .photo,
                    receipt.state == .added
                else { throw DropFailure.api(.unreadable) }
                return receipt.dropId
            case .unauthorized: throw DropFailure.api(.signedOut)
            case .forbidden(let answer):
                throw DropFailure.api(
                    Self.failure(try answer.body.json.code, among: [.profileIncomplete]))
            case .notFound: throw DropFailure.api(.notFound)
            case .conflict(let answer):
                throw Self.dropFailure(
                    try answer.body.json,
                    among: [
                        .idempotencyConflict, .occurrenceClosed, .membershipChanged,
                        .mediaNotReady, .duplicateDrop, .quotaFull, .externalLimit, .photoLimit,
                    ])
            case .tooManyRequests: throw DropFailure.api(.unavailable)
            case .badRequest: throw DropFailure.api(.refused)
            case .undocumented(let status, _): throw DropFailure.api(Self.failure(status: status))
            }
        }
    }

    /// `call(_:)` for the drop calls, whose failures are `DropFailure`s.
    func dropCall<T>(_ body: (Client) async throws -> T) async throws(DropFailure) -> T {
        do {
            return try await body(client)
        } catch let failure as DropFailure {
            throw failure
        } catch let failure as APIFailure {
            throw .api(failure)
        } catch {
            throw .api(Self.failure(error))
        }
    }

    /// A drop call's 409, among the codes the operation documents; any other is refused. Nothing
    /// was carried out, so none of them is retried under the same key by itself.
    static func dropFailure(
        _ error: Components.Schemas._Error, among codes: Set<Components.Schemas.ErrorCode>
    ) -> DropFailure {
        guard codes.contains(error.code) else { return .api(.refused) }
        switch error.code {
        case .occurrenceClosed: return .occurrenceClosed(next: nextDay(of: error))
        case .quotaFull: return .quotaFull(next: nextDay(of: error))
        case .photoLimit: return .photoLimit(next: nextDay(of: error))
        case .mediaNotReady: return .mediaNotReady
        case .duplicateDrop: return .duplicate
        case .membershipChanged: return .api(.membershipChanged)
        default: return .api(.refused)
        }
    }

    /// A closed or full day's `next_target`, only when it's the same person's day as `target`, and
    /// its date reads: otherwise none, and the person chooses again (T4).
    static func nextDay(of error: Components.Schemas._Error) -> ShareRosterDay? {
        guard let next = error.nextTarget, let target = error.target,
            next.star.membershipId == target.star.membershipId, next.clubId == target.clubId,
            let date = LocalDate(iso: next.localDate)
        else { return nil }
        return ShareRosterDay(occurrenceID: next.id, localDate: date)
    }
}

// MARK: The generated types, as TadayoCore's

extension PendingUpload {
    /// A drop photo's upload, with its signed URL only while it's pending. A replay under the same
    /// key answers with the stored body, which still says pending; once the bytes are in, Storage
    /// won't sign again and the answer has no URL, so the add goes on to complete the upload.
    init(_ upload: Components.Schemas.Upload) throws(DropFailure) {
        guard upload.purpose == .dropPhoto else { throw .api(.unreadable) }
        switch (upload.state, upload.signedUpload) {
        case (.pending, let signed?):
            guard let url = URL(string: signed.url), url.scheme == "https" else {
                throw .api(.unreadable)
            }
            self.init(
                id: upload.id,
                signed: SignedUpload(
                    url: url, method: signed.method.rawValue,
                    headers: signed.headers.additionalProperties, expiresAt: signed.expiresAt))
        case (_, .some):
            throw .api(.unreadable)
        case (_, nil):
            self.init(id: upload.id, signed: nil)
        }
    }
}

extension UploadState {
    /// The state of the upload asked for, and of a drop's photo.
    init(_ status: Components.Schemas.UploadStatus, answering uploadID: String) throws(DropFailure)
    {
        guard status.id == uploadID, status.purpose == .dropPhoto,
            let state = UploadState(rawValue: status.state.rawValue)
        else { throw .api(.unreadable) }
        self = state
    }
}
