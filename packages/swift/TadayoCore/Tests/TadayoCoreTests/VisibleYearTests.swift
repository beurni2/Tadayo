import Foundation
import Testing

@testable import TadayoCore

/// Whether a live date shows its year (handoff 12's `timeAndYear.liveHomeFriendsAdd`), from the
/// server's clock alone (T1).
struct VisibleYearTests {
    let newYork = TimeZone(identifier: "America/New_York")!
    let auckland = TimeZone(identifier: "Pacific/Auckland")!
    let london = TimeZone(identifier: "Europe/London")!

    /// 2026-11-16 14:41 UTC.
    let november = Date(timeIntervalSince1970: 1_794_840_060)

    @Test func aDateInTheClubsCurrentYearLeavesItOut() {
        let date = LocalDate(year: 2026, month: 11, day: 23)!
        #expect(
            !VisibleYear.needed(
                for: date, serverNow: november, clubZone: newYork, device: newYork))
    }

    @Test func aDateInTheNextYearShowsIt() {
        let date = LocalDate(year: 2027, month: 1, day: 4)!
        #expect(
            VisibleYear.needed(for: date, serverNow: november, clubZone: newYork, device: newYork))
    }

    /// The club's current year is the server's, in the club's zone: at 11 PM on 31 December in
    /// New York it's already 2027 in UTC, and a date on 1 January 2027 shows its year.
    @Test func theCurrentYearIsTheClubZones() {
        // 2027-01-01 04:00 UTC = 2026-12-31 11 PM in New York.
        let newYearsEve = Date(timeIntervalSince1970: 1_798_776_000)
        let date = LocalDate(year: 2027, month: 1, day: 1)!
        #expect(
            VisibleYear.needed(
                for: date, serverNow: newYearsEve, clubZone: newYork, device: newYork))
        let sameYear = LocalDate(year: 2026, month: 12, day: 31)!
        #expect(
            !VisibleYear.needed(
                for: sameYear, serverNow: newYearsEve, clubZone: newYork, device: newYork))
    }

    /// Read in the phone's zone across the date line, an opening on Saturday 31 December 2026 at
    /// 7 AM in New York is Sunday 1 January 2027 at 1 AM in Auckland: the dates cross a year.
    @Test func localAndClubDatesInDifferentYearsShowIt() {
        let date = LocalDate(year: 2026, month: 12, day: 31)!
        // 2026-12-31 12:00 UTC.
        let opensAt = Date(timeIntervalSince1970: 1_798_718_400)
        // 2026-12-30 12:00 UTC: 2026 in both zones.
        let now = Date(timeIntervalSince1970: 1_798_632_000)
        #expect(
            VisibleYear.needed(
                for: date, opensAt: opensAt, serverNow: now, clubZone: newYork, device: auckland))
    }

    @Test func anOpeningReadInAnotherZoneInTheSameYearLeavesItOut() {
        let date = LocalDate(year: 2026, month: 11, day: 7)!
        // 2026-11-07 12:00 UTC: Sunday 8 November at 1 AM in Auckland.
        let opensAt = Date(timeIntervalSince1970: 1_794_052_800)
        #expect(
            !VisibleYear.needed(
                for: date, opensAt: opensAt, serverNow: november, clubZone: newYork,
                device: auckland))
    }

    /// The phone's zone has its own current year: at 4 AM UTC on 1 January 2027 it's 2027 in
    /// London and still 2026 in New York, so an opening in December 2026 read in London shows its
    /// year, though the club's date doesn't need it.
    @Test func thePhoneZonesCurrentYearCounts() {
        let date = LocalDate(year: 2026, month: 12, day: 31)!
        // 2026-12-31 12:00 UTC, 12 PM in London.
        let opensAt = Date(timeIntervalSince1970: 1_798_718_400)
        // 2027-01-01 04:00 UTC.
        let now = Date(timeIntervalSince1970: 1_798_776_000)
        #expect(
            VisibleYear.needed(
                for: date, opensAt: opensAt, serverNow: now, clubZone: newYork, device: london))
    }

    @Test func theClubsOwnZoneIsNeverReadTwice() {
        let date = LocalDate(year: 2026, month: 12, day: 31)!
        let opensAt = Date(timeIntervalSince1970: 1_798_718_400)
        let now = Date(timeIntervalSince1970: 1_798_632_000)
        #expect(
            !VisibleYear.needed(
                for: date, opensAt: opensAt, serverNow: now, clubZone: newYork, device: newYork))
    }
}
