import Foundation

/// Runs one add as far as it can go now (`docs/plans/ios-b2-spike-share.md` sections 0.7 and
/// 0.8): the calls, the waits for the photo's preparation and a few retries, until the caller must
/// put the photo's bytes (`put`), the add has ended, or no answer came after `retryLimit` tries.
/// Each change is saved before anything else happens, so a sheet that closes leaves the add where
/// it was; a change that can't be saved, because the add was removed meanwhile (Log out, Remove),
/// ends the run before another call (T11). The extension runs it at Add and when its `PUT` ends;
/// the app runs it for the adds the extension left. `stepLimit` bounds one run, so no add spins:
/// what's left waits for the next.
@MainActor public struct ShareRunner {
    let adder: ShareAdder
    let save: @MainActor (ShareAddItem) -> Bool
    let put: @MainActor (SignedUpload, ShareAddItem) -> Void
    let sleep: @MainActor (Duration) async -> Void
    let changed: @MainActor (ShareAddItem) -> Void
    let retryLimit: Int
    let stepLimit: Int

    public init(
        adder: ShareAdder, save: @escaping @MainActor (ShareAddItem) -> Bool,
        put: @escaping @MainActor (SignedUpload, ShareAddItem) -> Void,
        sleep: @escaping @MainActor (Duration) async -> Void = { try? await Task.sleep(for: $0) },
        changed: @escaping @MainActor (ShareAddItem) -> Void = { _ in }, retryLimit: Int = 3,
        stepLimit: Int = 60
    ) {
        self.adder = adder
        self.save = save
        self.put = put
        self.sleep = sleep
        self.changed = changed
        self.retryLimit = retryLimit
        self.stepLimit = stepLimit
    }

    /// Runs `item` and gives back where it stopped.
    public func run(_ item: ShareAddItem) async -> ShareAddItem {
        var item = item
        var retries = 0
        for _ in 0..<stepLimit {
            let (next, step) = await adder.advance(item)
            if next != item {
                guard save(next) else { return item }
                item = next
                changed(item)
            }
            switch step {
            case .next:
                continue
            case .put(let signed):
                put(signed, item)
                return item
            case .wait(let seconds):
                await sleep(.seconds(seconds))
            case .retry:
                retries += 1
                guard retries < retryLimit else { return item }
                await sleep(.seconds(2 * retries))
            case .done:
                return item
            }
        }
        return item
    }
}

extension ShareTimings.Mark {
    /// The mark for reaching `stage` from `previous`, if it has one. The upload is signed again
    /// after a `PUT` whose bytes didn't land, which reserves nothing, so only the move from the
    /// reservation, or a first sight, is `reserved`.
    public static func reached(_ stage: ShareStage, from previous: ShareStage? = nil) -> Self? {
        switch stage {
        case .reserve: nil
        case .upload: previous == nil || previous == .reserve ? .reserved : nil
        case .put: .uploadCreated
        case .complete: nil
        case .prepare: .uploadCompleted
        case .commit: .ready
        case .added: .added
        case .kept: .kept
        }
    }
}

extension ShareTarget {
    /// The person's day with its exact date, "Debby’s Friday, December 4" (en-US), "Debby’s Friday
    /// 4 December" (en-GB): the day, as spec 03 names it, and the date in the phone's form (T31,
    /// T43).
    public func dayLine(labels: DateLabels) -> String {
        "\(labels.personDay(name: starName, date: localDate)), \(labels.dayMonth(localDate))"
    }

    /// The Add button's title, naming the person and the exact date it adds to (T31).
    public func addTitle(labels: DateLabels) -> String {
        "Add for \(dayLine(labels: labels))"
    }
}

/// A drop's caption as typed: at most `limit` characters, counted as a person sees them (D09).
public enum ShareCaption {
    public static let limit = 140

    /// `words` cut at the limit.
    public static func cut(_ words: String) -> String {
        words.count > limit ? String(words.prefix(limit)) : words
    }
}

extension ShareAddItem {
    /// The workbench's one status line (`docs/plans/ios-b2-spike-share.md` section 0.2): Added
    /// only once `createDrop` answered 201 (T20), pending never said as added, and a kept photo
    /// with why, the person's name and the exact dates, the day it wasn't added to and the next
    /// one (book p25, "Pending" and "Missed upload"; T4, T41 to T43). `running` says whether the
    /// add is still going on now (its calls, or its `PUT` in the background), or waits for the
    /// next time Tadayo opens.
    public func statusLine(labels: DateLabels, running: Bool = true) -> String {
        let day = target.dayLine(labels: labels)
        switch stage {
        case .reserve, .upload, .put, .complete, .prepare, .commit:
            return running
                ? "Not added yet: adding to \(day). It carries on if you close this."
                : "Not added yet to \(day): no answer from Tadayo. It tries again when Tadayo "
                    + "next opens."
        case .added:
            return "Added for \(labels.personDay(name: target.starName, date: target.localDate))"
        case .kept(.closed(let next)):
            return "Not added to \(day): that day has opened. The photo and caption are kept"
                + nextDay(next, labels: labels)
        case .kept(.quotaFull(let next)), .kept(.photoLimit(let next)):
            return "Not added to \(day): it has no room for another photo from you. The photo and "
                + "caption are kept" + nextDay(next, labels: labels)
        case .kept(.rejected):
            return "Not added: this photo can’t be used."
        case .kept(.held):
            return "Not added: this photo is on hold."
        case .kept(.duplicate):
            return "Not added: you already added this photo to \(day)."
        case .kept(.signedOut):
            return "Not added: open Tadayo and sign in, then share again."
        case .kept(.profileIncomplete):
            return "Not added: open Tadayo and finish your profile, then share again."
        case .kept(.membershipChanged):
            return "Not added: the club changed. Choose the day again."
        case .kept(.notFound):
            return "Not added: this add has lapsed, or \(day) can’t be found. Share the photo "
                + "again to start over."
        case .kept(.refused):
            return "Not added: the server refused it."
        }
    }

    /// "; Debby’s next day is Friday, December 11." or ".".
    private func nextDay(_ next: ShareRosterDay?, labels: DateLabels) -> String {
        guard let next else { return "." }
        return "; \(target.starName)’s next day is \(labels.fullDate(next.localDate))."
    }
}
