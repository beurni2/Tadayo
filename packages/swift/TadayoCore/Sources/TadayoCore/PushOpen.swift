import Foundation

/// What a tapped push opens (`docs/plans/ios-b2-spike-push.md` section 2.1; the payload the api
/// lane's `docs/plans/api-b2-spike-push.md` section 2.4 agreed with the ios lane on 2026-11-24):
/// `tadayo` is the payload's one custom key, and its `open` a closed set, of which this build knows
/// `day`, with the day's club and occurrence. Anything else, an unknown `open`, a missing or
/// misshapen id, or no `tadayo` at all, opens the app as it is (`home`), so a later value never
/// breaks this build. The alert's text is never read (T52).
public enum PushOpen: Sendable, Equatable {
    /// The club's day, after rechecking access (T38).
    case day(clubID: String, occurrenceID: String)
    /// The app as it is.
    case home

    /// The payload as iOS hands it over (`UNNotificationContent.userInfo`).
    public init(userInfo: [AnyHashable: Any]) {
        guard let tadayo = userInfo["tadayo"] as? [String: Any],
            tadayo["open"] as? String == "day",
            let club = tadayo["club_id"] as? String, Self.isID(club),
            let occurrence = tadayo["occurrence_id"] as? String, Self.isID(occurrence)
        else {
            self = .home
            return
        }
        self = .day(clubID: club, occurrenceID: occurrence)
    }

    /// The contract's `Id`: 1 to 64 of `[A-Za-z0-9_-]`.
    static func isID(_ text: String) -> Bool {
        (1...64).contains(text.utf8.count)
            && text.utf8.allSatisfy { byte in
                switch byte {
                case UInt8(ascii: "A")...UInt8(ascii: "Z"), UInt8(ascii: "a")...UInt8(ascii: "z"),
                    UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "-"), UInt8(ascii: "_"):
                    true
                default:
                    false
                }
            }
    }
}
