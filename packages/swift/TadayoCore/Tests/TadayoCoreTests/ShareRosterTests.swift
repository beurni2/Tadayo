import Foundation
import Testing

@testable import TadayoCore

/// The roster cache the app writes for the share extension's first frame
/// (`docs/plans/ios-b2-spike-share.md` sections 0.5 and 3).
@Suite struct ShareRosterTests {
    static let zone = "America/New_York"

    static func person(_ id: String, _ name: String) -> Person {
        Person(membershipID: id, displayName: name, avatarVersion: "v7")
    }

    static func day(_ id: String, star: Person, _ y: Int, _ m: Int, _ d: Int) -> Occurrence {
        Occurrence(
            id: id, clubID: "clb_1", star: star, localDate: LocalDate(year: y, month: m, day: d)!,
            revealAt: Date(timeIntervalSince1970: 1_800_000_000),
            closeAt: Date(timeIntervalSince1970: 1_800_064_800), phase: .collecting)
    }

    /// Debby's next day is `debbyDay` (Friday 4 December by default, none with nil).
    static func list(
        debbyDay: (String, LocalDate)? = ("occ_fri", LocalDate(year: 2026, month: 12, day: 4)!),
        ninaName: String = "Nina"
    ) -> MemberList {
        let debby = person("mem_debby", "Debby")
        let ben = person("mem_ben", "Ben")
        let nina = person("mem_nina", ninaName)
        return MemberList(
            serverClock: ServerClock(
                serverNow: Date(timeIntervalSince1970: 1_799_900_000),
                receivedAt: ContinuousClock.now),
            club: ClubRef(
                id: "clb_1", name: "Sunday people", timezone: zone, myMembershipID: "mem_ben"),
            members: [
                Member(
                    person: debby, position: 0, cover: 1,
                    nextDay: debbyDay.map {
                        day($0.0, star: debby, $0.1.year, $0.1.month, $0.1.day)
                    }, nextUp: true),
                Member(person: ben, position: 1, cover: 2, nextDay: nil, nextUp: false),
                Member(
                    person: nina, position: 2, cover: 3,
                    nextDay: day("occ_sat", star: nina, 2026, 12, 5), nextUp: false),
            ],
            openRevision: nil)
    }

    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(
            "share-roster-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func itKeepsTheClubTheMembersAndTheirNextDaysInTheServersOrder() {
        let roster = ShareRoster(list: Self.list(), accountID: "acc_ben")
        #expect(roster.accountID == "acc_ben")
        #expect(roster.clubID == "clb_1")
        #expect(roster.clubName == "Sunday people")
        #expect(roster.clubZone == Self.zone)
        #expect(roster.ownMemberID == "mem_ben")
        #expect(roster.members.map(\.memberID) == ["mem_debby", "mem_ben", "mem_nina"])
        #expect(roster.members.map(\.name) == ["Debby", "Ben", "Nina"])
        #expect(roster.members[0].next?.occurrenceID == "occ_fri")
        #expect(roster.members[0].next?.localDate == LocalDate(year: 2026, month: 12, day: 4))
        #expect(roster.members[1].next == nil)
        #expect(roster.members[2].next?.occurrenceID == "occ_sat")
    }

    @Test func aWrittenCacheReadsBackForItsAccountOnly() throws {
        let file = ShareRosterFile(folder: try Self.folder())
        let roster = ShareRoster(list: Self.list(), accountID: "acc_ben")
        try file.write(roster)
        #expect(file.read(accountID: "acc_ben") == roster)
        #expect(file.read(accountID: "acc_debby") == nil)
        // The first frame reads it before the account is known, and checks it after.
        #expect(file.readAnyAccount() == roster)
    }

    @Test func writingMakesTheFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            "share-roster-\(UUID().uuidString)/Share", isDirectory: true)
        let file = ShareRosterFile(folder: folder)
        try file.write(ShareRoster(list: Self.list(), accountID: "acc_ben"))
        #expect(file.readAnyAccount()?.clubID == "clb_1")
    }

    @Test func removeLeavesNothingToRead() throws {
        let folder = try Self.folder()
        let file = ShareRosterFile(folder: folder)
        try file.write(ShareRoster(list: Self.list(), accountID: "acc_ben"))
        file.remove()
        #expect(file.read(accountID: "acc_ben") == nil)
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
    }

    @Test func nothingButTheListedFieldsIsWritten() throws {
        // No caption, token, photograph, avatar version, URL or reveal time: only what the
        // extension's first frame shows (T11, T12).
        let file = ShareRosterFile(folder: try Self.folder())
        try file.write(ShareRoster(list: Self.list(), accountID: "acc_ben"))
        let data = try Data(contentsOf: file.url)
        let object = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(
            Set(object.keys)
                == [
                    "version", "account_id", "club_id", "club_name", "club_zone", "own_member_id",
                    "members",
                ])
        let members = try #require(object["members"] as? [[String: Any]])
        #expect(Set(members[0].keys) == ["member_id", "name", "next"])
        #expect(Set(members[1].keys) == ["member_id", "name"])
        let next = try #require(members[0]["next"] as? [String: Any])
        #expect(Set(next.keys) == ["occurrence_id", "local_date"])
        #expect(!String(decoding: data, as: UTF8.self).contains("v7"))
    }

    @Test func anotherVersionOrABrokenFileReadsAsNone() throws {
        let folder = try Self.folder()
        let file = ShareRosterFile(folder: folder)
        try file.write(ShareRoster(list: Self.list(), accountID: "acc_ben"))
        var object = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any])
        object["version"] = ShareRoster.currentVersion + 1
        try JSONSerialization.data(withJSONObject: object).write(to: file.url)
        #expect(file.read(accountID: "acc_ben") == nil)
        #expect(file.readAnyAccount() == nil)
        try Data("not json".utf8).write(to: file.url)
        #expect(file.read(accountID: "acc_ben") == nil)
        #expect(file.readAnyAccount() == nil)
    }

    @Test func aClubListThatNoLongerHoldsTheClubRemovesTheCache() throws {
        let file = ShareRosterFile(folder: try Self.folder())
        try file.write(ShareRoster(list: Self.list(), accountID: "acc_ben"))
        // A list that still holds the club keeps it.
        file.settle(clubs: ["clb_1", "clb_2"], accountID: "acc_ben")
        #expect(file.read(accountID: "acc_ben") != nil)
        // Ben left the club, or was removed: the next list no longer holds it (spec 07; T24).
        file.settle(clubs: ["clb_2"], accountID: "acc_ben")
        #expect(file.readAnyAccount() == nil)
        // Another account's cache is never kept for this one (T11).
        try file.write(ShareRoster(list: Self.list(), accountID: "acc_debby"))
        file.settle(clubs: ["clb_1"], accountID: "acc_ben")
        #expect(file.readAnyAccount() == nil)
    }
}
