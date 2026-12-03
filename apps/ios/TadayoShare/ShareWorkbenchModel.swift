import Foundation
import Observation
import TadayoAPI
import TadayoCore
import UniformTypeIdentifiers

/// Spike S1's workbench, what it shows and what its Add does (`docs/plans/ios-b2-spike-share.md`
/// section 0): the first frame from the app's roster cache, then the extension's own `/v1/me` and
/// `listMembers` answers, read together, in place of it, so the person and the exact date shown are
/// the ones Add targets (T4, T31). Add is offered only once both answered, for the account that
/// answered. One photo per add; a link is shown and never added in this build. Only `createDrop`'s
/// 201 says Added (T20). Nothing here prints a caption, a name or a URL (T52).
@MainActor @Observable final class ShareWorkbenchModel {
    /// What was shared.
    enum Shared: Equatable {
        case photos(Int)
        /// A link, by its host when one was read.
        case link(host: String?)
        case nothing
    }

    /// The caption's limit, in grapheme clusters (D09).
    static let captionLimit = ShareCaption.limit

    let clock: ShareClock
    private let providers: [NSItemProvider]
    private let client: TadayoAPIClient?
    private let queue: ShareQueue?
    private let labels = DateLabels()
    @ObservationIgnored private var work: ShareWork?
    @ObservationIgnored private var firstFrameMarked = false

    private(set) var choice: ShareChoice?
    private(set) var shared: Shared = .nothing
    /// The account `/v1/me` answered for, once it and `listMembers` both answered.
    private(set) var accountID: String?
    /// The one status line, under the choices.
    private(set) var line: String?
    private(set) var item: ShareAddItem?
    private(set) var adding = false
    private(set) var caption = ""

    init(
        clock: ShareClock, providers: [NSItemProvider], client: TadayoAPIClient?,
        queue: ShareQueue?
    ) {
        self.clock = clock
        self.providers = providers
        self.client = client
        self.queue = queue
    }

    /// The choices as they are now, and the line that says how the person's next day reads.
    var choosable: [ShareRosterMember] { choice?.choosable ?? [] }
    var chosenMemberID: String? { choice?.chosenMemberID }

    func isOwn(_ member: ShareRosterMember) -> Bool {
        member.memberID == choice?.roster.ownMemberID
    }

    /// "Friday, December 4": the exact date of a member's next day (T31).
    func date(of member: ShareRosterMember) -> String {
        member.next.map { labels.fullDate($0.localDate) } ?? ""
    }

    var canAdd: Bool {
        guard case .photos = shared else { return false }
        return accountID != nil && choice?.target != nil && item == nil && !adding
            && queue != nil
    }

    /// "Add for Debby’s Friday, December 4", with the exact date, or Add with nobody chosen.
    var addTitle: String {
        choice?.target?.addTitle(labels: labels) ?? "Add"
    }

    /// The cache's first frame, what was shared, then the fresh answers.
    func start() {
        let roster = ShareContainer.roster?.readAnyAccount()
        clock.mark(.cacheRead)
        choice = roster.map(ShareChoice.init(roster:))
        shared = Self.shared(in: providers)
        if roster == nil {
            line = "Open Tadayo, then its Friends tab, and share again."
            return
        }
        if client == nil {
            line = "This build can’t reach Tadayo."
            return
        }
        Task { await check() }
        if case .link = shared { Task { await readLinkHost() } }
    }

    /// The choices are on screen: the 500 ms budget's end.
    func choicesAppeared() {
        guard !firstFrameMarked else { return }
        firstFrameMarked = true
        clock.mark(.firstFrame)
    }

    /// The caption as typed, cut at its limit.
    func setCaption(_ words: String) {
        caption = ShareCaption.cut(words)
    }

    func choose(_ memberID: String) {
        guard item == nil else { return }
        choice?.choose(memberID)
        if line != nil, accountID != nil { line = nil }
    }

    /// Reads who's signed in and the club's members together, and shows what they say.
    private func check() async {
        guard let client, let roster = choice?.roster else { return }
        let clubID = roster.clubID
        async let me = Self.result { () async throws(APIFailure) in try await client.me() }
        async let members = Self.result { () async throws(APIFailure) in
            try await client.members(of: clubID)
        }
        let (account, list) = await (me, members)
        clock.mark(.membersAnswered)
        switch (account, list) {
        case (.success(let account), .success(let list)):
            let chosenName = choice?.target?.starName
            choice?.replace(with: ShareRoster(list: list, accountID: account.id))
            accountID = account.id
            line = changeLine(chosenName: chosenName)
        // The cache's names and days stay on screen only while the API still shows them to this
        // account (T11).
        case (.failure(.signedOut), _), (_, .failure(.signedOut)):
            choice = nil
            line = "Not added: open Tadayo and sign in, then share again."
        case (_, .failure(.notFound)):
            choice = nil
            line = "Open Tadayo, then its Friends tab, and share again."
        default:
            line = "Tadayo can’t be reached. Close this and share again."
        }
    }

    private func changeLine(chosenName: String?) -> String? {
        switch choice?.change {
        case .chosenDayMoved:
            guard let target = choice?.target else { return nil }
            return "\(target.starName)’s next day has changed: it’s "
                + "\(labels.fullDate(target.localDate)) now."
        case .chosenDayGone:
            guard let chosenName else { return "Choose the day again." }
            return "\(chosenName) has no next day now. Choose the day again."
        case .updated:
            return "Updated: this is the club as it is now."
        case nil:
            return nil
        }
    }

    /// Converts the first photo, keeps the add with its keys made now (T19), and runs it. The
    /// system is asked to keep the extension running until the photo is handed to the background
    /// session, so closing the sheet at once doesn't stop the add before its upload has begun.
    /// While the photo converts, `/v1/me` is asked again, and the add is made only if it still
    /// names the account the choices were read for: every call takes the session the shared
    /// keychain holds at that moment, which the app may have changed while the sheet was open
    /// (T11).
    func add() async {
        guard canAdd, let accountID, let target = choice?.target, let client, let queue,
            let provider = providers.first(where: Self.isPhoto)
        else { return }
        adding = true
        let alive = KeptAlive(reason: "share-add")
        defer {
            alive.end()
            adding = false
        }
        let startedAt = Date()
        clock.mark(.add)
        // Spike S2: the memory before the conversion, then the photo's own size and type, are
        // written first, so they're in the log even if the system ends the extension while
        // converting. The footprint is read every 10 ms while it converts, since the process's
        // own peak may be an earlier share's. A conversion that fails is marked too, so the log
        // tells it from one the system ended. The check for metadata left comes after
        // `converted`, so the conversion's time holds the conversion alone.
        clock.record(MemoryUse.read(at: .add))
        async let signedIn = Self.result { () async throws(APIFailure) in try await client.me() }
        let sampler = PeakSampler(read: { MemoryUse.footprint() })
        let converted = await Self.convert(provider, into: queue.folder, timings: clock.file)
        let sampledPeak = sampler.stop()
        let ended: ShareTimings.Mark = converted == nil ? .conversionFailed : .converted
        clock.mark(ended)
        clock.record(MemoryUse.read(at: ended, sampledPeak: sampledPeak))
        if let converted {
            clock.record(PhotoConversion.facts(of: converted, at: queue.photoURL(converted.photo)))
        }
        let account = await signedIn
        guard let photo = converted?.photo else {
            line = "Not added: this photo can’t be read."
            return
        }
        guard case .success(let now) = account, now.id == accountID else {
            try? FileManager.default.removeItem(at: queue.photoURL(photo))
            refuse(account)
            return
        }
        let words = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        let made = ShareAddItem(
            accountID: accountID, target: target, caption: words.isEmpty ? nil : words,
            photo: photo, startedAt: startedAt)
        do {
            try queue.add(made)
        } catch {
            try? FileManager.default.removeItem(at: queue.photoURL(photo))
            line = "Not added: the photo couldn’t be kept."
            return
        }
        item = made
        line = made.statusLine(labels: labels)
        // The account is asked of `/v1/me` before each run and each `PUT`'s end, never taken from
        // what this sheet read, and nothing here holds the sheet: the add goes on from its
        // `PUT`'s end even once the sheet has gone.
        let work = ShareWork(
            service: client, queue: queue, account: { [client] in try? await client.me().id },
            put: { signed, file, itemID in
                ShareUploads.named(ShareContainer.extensionUploads)
                    .put(signed, from: file, for: itemID)
            },
            mark: { [clock] in clock.mark($0) })
        work.changed = { [weak self] item in self?.show(item) }
        self.work = work
        let uploads = ShareUploads.named(ShareContainer.extensionUploads)
        uploads.ended = { [weak self] itemID, succeeded in
            // The system is asked to keep the extension running while the add goes on to its
            // commit.
            let alive = KeptAlive(reason: "share-add")
            Task {
                let stopped = await work.putEnded(itemID, succeeded: succeeded)
                alive.end()
                if let stopped { self?.settle(stopped) }
            }
        }
        settle(await work.run(made))
    }

    /// The add isn't made: `/v1/me` no longer names the account the choices were read for, or
    /// didn't answer.
    private func refuse(_ account: Result<Account, APIFailure>) {
        switch account {
        case .success:
            choice = nil
            accountID = nil
            line = "Not added: Tadayo is signed in to another account now. Share again."
        case .failure(.signedOut):
            choice = nil
            accountID = nil
            line = "Not added: open Tadayo and sign in, then share again."
        case .failure:
            line = "Not added: Tadayo can’t be reached. Close this and share again."
        }
    }

    private func show(_ changed: ShareAddItem, running: Bool = true) {
        guard changed.id == item?.id else { return }
        item = changed
        line = changed.statusLine(labels: labels, running: running)
    }

    /// Where a run stopped. Still pending, the add goes on only while its photo is being put;
    /// otherwise its tries had no answer, and it waits for the next time Tadayo opens.
    private func settle(_ stopped: ShareAddItem) {
        show(stopped, running: !stopped.isPending || work?.isPutting(stopped.id) == true)
    }

    /// How many photos there are, or the link, or nothing this build takes.
    static func shared(in providers: [NSItemProvider]) -> Shared {
        let photos = providers.filter(isPhoto).count
        if photos > 0 { return .photos(photos) }
        if providers.contains(where: isLink) { return .link(host: nil) }
        return .nothing
    }

    private func readLinkHost() async {
        guard let provider = providers.first(where: Self.isLink) else { return }
        let host = await Self.host(of: provider)
        if case .link = shared { shared = .link(host: host) }
    }

    static func isPhoto(_ provider: NSItemProvider) -> Bool {
        provider.hasItemConformingToTypeIdentifier(UTType.image.identifier)
    }

    static func isLink(_ provider: NSItemProvider) -> Bool {
        provider.hasItemConformingToTypeIdentifier(UTType.url.identifier)
            || provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier)
    }

    /// The host of the link a provider holds, as a URL or in shared text.
    private static func host(of provider: NSItemProvider) async -> String? {
        if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
            return await withCheckedContinuation { continuation in
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    continuation.resume(returning: url?.host())
                }
            }
        }
        return await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: String.self) { text, _ in
                continuation.resume(returning: text.flatMap(firstLinkHost))
            }
        }
    }

    private nonisolated static func firstLinkHost(in text: String) -> String? {
        guard
            let detector = try? NSDataDetector(
                types: NSTextCheckingResult.CheckingType.link.rawValue),
            let match = detector.firstMatch(
                in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        return match.url?.host()
    }

    /// The provider's photo as a file, converted while the file is still there; its own size and
    /// type are written to `timings` before it converts (spike S2).
    private static func convert(
        _ provider: NSItemProvider, into folder: URL, timings: ShareTimingsFile?
    ) async -> PhotoConversion.Converted? {
        await withCheckedContinuation { continuation in
            _ = provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) {
                url, _ in
                continuation.resume(
                    returning: url.flatMap { file in
                        try? PhotoConversion.convert(file, into: folder) {
                            ShareClock.record($0, in: timings)
                        }
                    })
            }
        }
    }

    private nonisolated static func result<T: Sendable>(
        _ body: @Sendable () async throws(APIFailure) -> T
    ) async -> Result<T, APIFailure> {
        do {
            return .success(try await body())
        } catch {
            return .failure(error)
        }
    }
}

/// The system's leave to keep the extension running while an add goes on, even once the sheet has
/// closed, up to `end` or until the system needs it to stop (`docs/plans/ios-b2-spike-share.md`
/// section 0.8).
final class KeptAlive: Sendable {
    private let done = DispatchSemaphore(value: 0)

    init(reason: String) {
        let done = self.done
        ProcessInfo.processInfo.performExpiringActivity(withReason: reason) { expired in
            // Called first with false on a thread of its own, which waits for `end`; called again
            // with true when the system needs the time back, which lets that wait go.
            if expired { done.signal() } else { done.wait() }
        }
    }

    func end() { done.signal() }
}
