import Foundation

/// Whether a live date on Home, Friends or Add shows its year where it's seen (handoff 12's
/// `timeAndYear.liveHomeFriendsAdd`): it leaves the year out only when the date is in the current
/// year of the zone it's written in, by the server's clock, never the phone's (T1). So a date in
/// the club's zone shows its year when it isn't in the club's current year; and an opening read in
/// the phone's zone as well shows it when that local date isn't in the phone zone's current year,
/// or when the local and club dates fall in different years. Spoken dates always carry the year
/// (FQ44); this decides only what's seen.
public enum VisibleYear {
    /// - Parameters:
    ///   - date: the occurrence's own date in the club's zone (`local_date`).
    ///   - opensAt: the instant it opens (`reveal_at`), when it's also read in the phone's zone;
    ///     nil when it's read in the club's zone alone.
    ///   - serverNow: the server's time, from `ServerClock`.
    public static func needed(
        for date: LocalDate, opensAt: Date? = nil, serverNow: Date, clubZone: TimeZone,
        device: TimeZone
    ) -> Bool {
        if date.year != year(of: serverNow, in: clubZone) { return true }
        guard let opensAt, device.identifier != clubZone.identifier else { return false }
        let local = year(of: opensAt, in: device)
        return local != year(of: serverNow, in: device) || local != date.year
    }

    private static func year(of instant: Date, in zone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.component(.year, from: instant)
    }
}
