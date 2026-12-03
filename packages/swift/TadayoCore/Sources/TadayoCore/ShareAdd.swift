import Foundation

// One add from the share extension, as a state machine over the drop calls
// (`docs/plans/ios-b2-spike-share.md` sections 0.7 and 0.8). The extension starts it; when the
// sheet closes first, the app finishes the same item with the same keys. Only `createDrop`'s 201
// is Added (T20); a closed day keeps the photo with the next date and is never committed to
// silently (T3, T4).

/// The signed upload URL for the caller's own pending upload, used exactly as given: its method
/// and its headers. It is the only storage URL the app ever gets (T12), and it is never kept in
/// a file: a later step asks `createUpload` again under the same key, which signs a new one while
/// the upload is pending. Its token is in the URL, so nothing printed, reflected or dumped shows
/// the URL or the headers (T52).
public struct SignedUpload: Sendable, Equatable, CustomStringConvertible,
    CustomDebugStringConvertible, CustomReflectable
{
    public let url: URL
    public let method: String
    public let headers: [String: String]
    public let expiresAt: Date

    public init(url: URL, method: String, headers: [String: String], expiresAt: Date) {
        self.url = url
        self.method = method
        self.headers = headers
        self.expiresAt = expiresAt
    }

    public var description: String { "SignedUpload" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}

/// `createUpload`'s answer: the upload's id, and its signed URL while the server signs one. A
/// replay under the same key once the bytes are in storage, or for an upload no longer pending,
/// has no URL, and the add goes on to `completeUpload`. Printed, it shows neither (T52).
public struct PendingUpload: Sendable, Equatable, CustomStringConvertible,
    CustomDebugStringConvertible, CustomReflectable
{
    public let id: String
    public let signed: SignedUpload?

    public init(id: String, signed: SignedUpload?) {
        self.id = id
        self.signed = signed
    }

    public var description: String { signed == nil ? "PendingUpload" : "PendingUpload(signed)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}

/// An upload's state (`UploadState` in the contract).
public enum UploadState: String, Sendable, Equatable, Codable {
    /// Waiting for the bytes.
    case pending
    /// Being checked, decoded, stripped and scanned (spec 33).
    case preparing
    /// Can be committed.
    case ready
    /// On a moderation hold, with no reason (T29).
    case held
    /// Can't be used.
    case rejected
}

/// A drop call's failure: the failures every call shares, and the ones only the drop calls
/// have.
public enum DropFailure: Error, Sendable, Equatable {
    case api(APIFailure)
    /// `OCCURRENCE_CLOSED`: the day's cutoff passed (T3). `next` is the same person's next day,
    /// for the person to confirm; nothing was moved (T4).
    case occurrenceClosed(next: ShareRosterDay?)
    /// `QUOTA_FULL`: the caller's whole allowance for their role in that day (T17). `next` is the
    /// same person's next day, for the person to confirm (T4).
    case quotaFull(next: ShareRosterDay?)
    /// `PHOTO_LIMIT`: the caller's photos for that day (T17). `next` as for `quotaFull`.
    case photoLimit(next: ShareRosterDay?)
    /// `MEDIA_NOT_READY`: the bytes aren't in storage yet (`completeUpload`), or the upload isn't
    /// ready yet (`createDrop`).
    case mediaNotReady
    /// `DUPLICATE_DROP`: the caller already added this photo to this day (T21).
    case duplicate
}

/// The drop calls an add makes, in the order it makes them (section 0.7).
public protocol DropService: Sendable {
    /// `createReservation` for a photo: the reservation's id.
    func reservePhoto(in occurrenceID: String, key: IdempotencyKey) async throws(DropFailure)
        -> String
    /// `createUpload` for a drop's photo.
    func createPhotoUpload(
        reservationID: String, contentType: String, byteSize: Int, key: IdempotencyKey
    ) async throws(DropFailure) -> PendingUpload
    /// `completeUpload`: the bytes are in.
    func completeUpload(_ uploadID: String) async throws(DropFailure) -> UploadState
    /// `getUpload`: the upload's state.
    func upload(_ uploadID: String) async throws(DropFailure) -> UploadState
    /// `createDrop` with the reservation and the upload: the drop's id.
    func createPhotoDrop(
        in occurrenceID: String, reservationID: String, uploadID: String, caption: String?,
        key: IdempotencyKey
    ) async throws(DropFailure) -> String
}

/// The person and the exact date the add is for, as shown before Add (T31).
public struct ShareTarget: Sendable, Equatable, Codable {
    public let occurrenceID: String
    public let starName: String
    public let localDate: LocalDate

    public init(occurrenceID: String, starName: String, localDate: LocalDate) {
        self.occurrenceID = occurrenceID
        self.starName = starName
        self.localDate = localDate
    }

    enum CodingKeys: String, CodingKey {
        case occurrenceID = "occurrence_id"
        case starName = "star_name"
        case localDate = "local_date"
    }
}

/// The converted photo, a file in the app group's container (ADR-014).
public struct SharePhoto: Sendable, Equatable, Codable {
    public let fileName: String
    public let contentType: String
    public let byteSize: Int

    public init(fileName: String, contentType: String, byteSize: Int) {
        self.fileName = fileName
        self.contentType = contentType
        self.byteSize = byteSize
    }

    enum CodingKeys: String, CodingKey {
        case fileName = "file_name"
        case contentType = "content_type"
        case byteSize = "byte_size"
    }
}

/// Why an add stopped with the photo kept and nothing added: each needs the person, so none is
/// retried on its own (section 0.8).
public enum ShareKept: Sendable, Equatable, Codable {
    /// The day's cutoff passed. `next` is the same person's next day, for the person to confirm;
    /// the add never goes there by itself (T3, T4).
    case closed(next: ShareRosterDay?)
    /// The person's allowance for the day is used (T17); `next` as for `closed` (T4).
    case quotaFull(next: ShareRosterDay?)
    case photoLimit(next: ShareRosterDay?)
    /// The photo can't be used.
    case rejected
    /// The photo is on a moderation hold (T29).
    case held
    /// The person already added this photo to this day (T21).
    case duplicate
    /// No session: open Tadayo and sign in.
    case signedOut
    /// The profile isn't finished.
    case profileIncomplete
    /// The person's membership changed, so the day must be chosen again (T4).
    case membershipChanged
    /// The day, the reservation or the upload is gone or has lapsed; adding again starts new
    /// keys.
    case notFound
    /// Any other refusal: nothing was carried out.
    case refused
}

/// Where an add is.
public enum ShareStage: Sendable, Equatable, Codable {
    /// `createReservation`.
    case reserve
    /// `createUpload` (or its replay, which signs again while the upload is pending).
    case upload
    /// The `PUT` to the signed URL, done by the caller; `putFinished()` moves on.
    case put
    /// `completeUpload`.
    case complete
    /// `getUpload` until ready.
    case prepare
    /// `createDrop`.
    case commit
    /// `createDrop` answered 201: the only stage that says Added (T20).
    case added(dropID: String)
    /// Stopped with the photo kept, for the person.
    case kept(ShareKept)
}

/// What the caller does next.
public enum ShareStep: Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible,
    CustomReflectable
{
    /// One call answered: save the item and advance again at once.
    case next
    /// Put the photo's bytes to `SignedUpload`, exactly as signed, then call `putFinished()`.
    case put(SignedUpload)
    /// The photo is being prepared: wait this long, then advance again.
    case wait(seconds: Int)
    /// No answer, or the server is busy: advance again later, with the same keys (T19).
    case retry
    /// The add has ended: `stage` is Added or kept.
    case done

    public var isPut: Bool {
        if case .put = self { return true }
        return false
    }

    /// The step's name alone: a `PUT`'s signed URL is never printed (T52).
    public var description: String {
        switch self {
        case .next: "next"
        case .put: "put"
        case .wait(let seconds): "wait(\(seconds))"
        case .retry: "retry"
        case .done: "done"
        }
    }

    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}

/// One add, as the extension starts it and the app finishes it: kept in the app group's
/// container under the account id (section 0.8). The three keys are made once, when Add is
/// tapped, and every retry of a command sends its own key again (T19). The caption never reaches
/// anything printed, reflected or dumped (T52).
public struct ShareAddItem: Sendable, Equatable, Codable, CustomStringConvertible,
    CustomReflectable
{
    public let accountID: String
    public let target: ShareTarget
    public let caption: String?
    public let photo: SharePhoto
    public let startedAt: Date
    public let reserveKey: IdempotencyKey
    public let uploadKey: IdempotencyKey
    public let dropKey: IdempotencyKey
    public internal(set) var reservationID: String?
    public internal(set) var uploadID: String?
    public internal(set) var stage: ShareStage

    public init(
        accountID: String, target: ShareTarget, caption: String?, photo: SharePhoto,
        startedAt: Date
    ) {
        self.accountID = accountID
        self.target = target
        self.caption = caption
        self.photo = photo
        self.startedAt = startedAt
        reserveKey = .make(at: startedAt)
        uploadKey = .make(at: startedAt)
        dropKey = .make(at: startedAt)
        stage = .reserve
    }

    /// The item's own name, for its file: its first key, made at Add.
    public var id: String { reserveKey.description }

    /// True only once `createDrop` answered 201 (T20).
    public var isAdded: Bool {
        if case .added = stage { return true }
        return false
    }

    /// Neither added nor kept: there's more to do.
    public var isPending: Bool {
        switch stage {
        case .added, .kept: false
        default: true
        }
    }

    /// The `PUT` succeeded: the next step completes the upload.
    public func putFinished() -> ShareAddItem {
        guard stage == .put || stage == .upload, uploadID != nil else { return self }
        var item = self
        item.stage = .complete
        return item
    }

    public var description: String { "ShareAddItem(\(stage))" }
    public var customMirror: Mirror { Mirror(self, children: ["stage": stage]) }

    enum CodingKeys: String, CodingKey {
        case accountID = "account_id"
        case target
        case caption
        case photo
        case startedAt = "started_at"
        case reserveKey = "reserve_key"
        case uploadKey = "upload_key"
        case dropKey = "drop_key"
        case reservationID = "reservation_id"
        case uploadID = "upload_id"
        case stage
    }
}

/// Moves an add along: each `advance` makes one call and says what the caller does next (go on, a
/// `PUT`, a wait, a retry) or that the add has ended, so the caller saves the item after every
/// answer. It never sleeps and keeps nothing of its own, so the extension and the app can each run
/// the same item.
public struct ShareAdder: Sendable {
    let service: any DropService

    public init(service: any DropService) {
        self.service = service
    }

    public func advance(_ item: ShareAddItem) async -> (ShareAddItem, ShareStep) {
        var item = item
        do throws(DropFailure) {
            let step = try await move(&item) ?? .next
            return (item, step)
        } catch {
            return stop(item, on: error)
        }
    }

    /// One call for the item's stage. Nil when the next stage can go on at once.
    private func move(_ item: inout ShareAddItem) async throws(DropFailure) -> ShareStep? {
        switch item.stage {
        case .added, .kept:
            return .done
        case .reserve:
            item.reservationID = try await service.reservePhoto(
                in: item.target.occurrenceID, key: item.reserveKey)
            item.stage = .upload
            return nil
        case .upload, .put:
            guard let reservationID = item.reservationID else { return restart(&item) }
            let upload = try await service.createPhotoUpload(
                reservationID: reservationID, contentType: item.photo.contentType,
                byteSize: item.photo.byteSize, key: item.uploadKey)
            item.uploadID = upload.id
            guard let signed = upload.signed else {
                item.stage = .complete
                return nil
            }
            item.stage = .put
            return .put(signed)
        case .complete:
            guard let uploadID = item.uploadID else { return restart(&item) }
            do throws(DropFailure) {
                return settle(&item, try await service.completeUpload(uploadID))
            } catch .mediaNotReady {
                // The bytes aren't in storage: sign again under the same key and put them again,
                // after a pause, so an upload that never takes them can't spin.
                item.stage = .upload
                return .wait(seconds: 1)
            }
        case .prepare:
            guard let uploadID = item.uploadID else { return restart(&item) }
            return settle(&item, try await service.upload(uploadID))
        case .commit:
            guard let reservationID = item.reservationID, let uploadID = item.uploadID else {
                return restart(&item)
            }
            do throws(DropFailure) {
                let dropID = try await service.createPhotoDrop(
                    in: item.target.occurrenceID, reservationID: reservationID,
                    uploadID: uploadID, caption: item.caption, key: item.dropKey)
                item.stage = .added(dropID: dropID)
                return .done
            } catch .mediaNotReady {
                item.stage = .prepare
                return .wait(seconds: 1)
            }
        }
    }

    /// What an upload's state means for the add.
    private func settle(_ item: inout ShareAddItem, _ state: UploadState) -> ShareStep? {
        switch state {
        case .ready:
            item.stage = .commit
            return nil
        case .preparing:
            item.stage = .prepare
            return .wait(seconds: 1)
        case .pending:
            item.stage = .upload
            return .wait(seconds: 1)
        case .rejected:
            item.stage = .kept(.rejected)
            return .done
        case .held:
            item.stage = .kept(.held)
            return .done
        }
    }

    /// A stage whose id is missing (a file from another build): start again at the reservation,
    /// whose key replays the same answer.
    private func restart(_ item: inout ShareAddItem) -> ShareStep? {
        item.stage = .reserve
        return nil
    }

    /// A failure: retried with the same keys when no answer came, kept for the person otherwise.
    private func stop(_ item: ShareAddItem, on failure: DropFailure) -> (ShareAddItem, ShareStep) {
        var item = item
        let kept: ShareKept
        switch failure {
        case .api(.network), .api(.unavailable), .api(.unreadable):
            return (item, .retry)
        case .mediaNotReady:
            item.stage = .prepare
            return (item, .wait(seconds: 1))
        case .occurrenceClosed(let next): kept = .closed(next: next)
        case .quotaFull(let next): kept = .quotaFull(next: next)
        case .photoLimit(let next): kept = .photoLimit(next: next)
        case .duplicate: kept = .duplicate
        case .api(.signedOut): kept = .signedOut
        case .api(.profileIncomplete): kept = .profileIncomplete
        case .api(.membershipChanged): kept = .membershipChanged
        case .api(.notFound): kept = .notFound
        case .api: kept = .refused
        }
        item.stage = .kept(kept)
        return (item, .done)
    }
}
