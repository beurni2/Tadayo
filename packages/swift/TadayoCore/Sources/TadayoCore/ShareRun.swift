import Foundation

/// Runs one add as far as it can go now (`docs/plans/ios-b2-spike-share.md` sections 0.7 and
/// 0.8): the calls, the waits for the photo's preparation and a few retries, until the caller must
/// put the photo's bytes (`put`), the add has ended, or no answer came after `retryLimit` tries.
/// Each change is saved before anything else happens, so a sheet that closes leaves the add where
/// it was. The extension runs it at Add and when its `PUT` ends; the app runs it for the adds the
/// extension left. `stepLimit` bounds one run, so no add spins: what's left waits for the next.
@MainActor public struct ShareRunner {
    let adder: ShareAdder
    let save: @MainActor (ShareAddItem) -> Void
    let put: @MainActor (SignedUpload, ShareAddItem) -> Void
    let sleep: @MainActor (Duration) async -> Void
    let changed: @MainActor (ShareAddItem) -> Void
    let retryLimit: Int
    let stepLimit: Int

    public init(
        adder: ShareAdder, save: @escaping @MainActor (ShareAddItem) -> Void,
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
                item = next
                save(item)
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
    /// The mark for reaching `stage`, if it has one.
    public static func reached(_ stage: ShareStage) -> Self? {
        switch stage {
        case .reserve: nil
        case .upload: .reserved
        case .put: .uploadCreated
        case .complete: nil
        case .prepare: .uploadCompleted
        case .commit: .ready
        case .added: .added
        case .kept: .kept
        }
    }
}

extension ShareAddItem {
    /// The workbench's one status line (`docs/plans/ios-b2-spike-share.md` section 0.2): Added
    /// only once `createDrop` answered 201 (T20), pending never said as added, and a kept photo
    /// with why, the person's name and the exact date (T41 to T43).
    public func statusLine(labels: DateLabels) -> String {
        let day = labels.personDay(name: target.starName, date: target.localDate)
        switch stage {
        case .reserve, .upload, .put, .complete, .prepare, .commit:
            return "Not added yet: in progress. It carries on if you close this."
        case .added:
            return "Added for \(day)"
        case .kept(.closed(let next?)):
            return "Not added: \(day) has closed. The photo is kept; "
                + "\(target.starName)’s next day is \(labels.fullDate(next.localDate))."
        case .kept(.closed(nil)):
            return "Not added: \(day) has closed. The photo is kept."
        case .kept(.quotaFull), .kept(.photoLimit):
            return "Not added: \(day) has no room for another photo from you. The photo is kept."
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
            return "Not added: that day can’t be found. Share again to start over."
        case .kept(.refused):
            return "Not added: the server refused it."
        }
    }
}
