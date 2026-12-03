import Foundation

/// The roster cache the app writes to the app group's container for the share extension's first
/// frame (`docs/plans/ios-b2-spike-share.md` section 0.5; `docs/TECH-DESIGN.md` section 4): the
/// selected club's members as its last `listMembers` answer gave them, under the account it was
/// read for. It holds only what the extension shows before its own read answers: the club, each
/// member's name and next day. Never a caption, a token, a photograph, an avatar's version, a
/// time or a URL (T11, T12). The extension reads the members again at once and shows what that
/// answer says before Add (T4).
public struct ShareRoster: Sendable, Equatable, Codable {
    /// The file's shape. A file of another version reads as none.
    public static let currentVersion = 1

    public let version: Int
    public let accountID: String
    public let clubID: String
    public let clubName: String
    /// The club's IANA zone, in which each date is the club's (spec 05).
    public let clubZone: String
    /// The caller's own membership, so the extension knows which member is You.
    public let ownMemberID: String
    /// In the server's `position` order (spec 09).
    public let members: [ShareRosterMember]

    /// The cache of `list`, read for `accountID`.
    public init(list: MemberList, accountID: String) {
        self.version = Self.currentVersion
        self.accountID = accountID
        self.clubID = list.club.id
        self.clubName = list.club.name
        self.clubZone = list.club.timezone
        self.ownMemberID = list.club.myMembershipID
        self.members = list.members.map {
            ShareRosterMember(
                memberID: $0.person.membershipID, name: $0.person.displayName,
                next: $0.nextDay.map {
                    ShareRosterDay(occurrenceID: $0.id, localDate: $0.localDate)
                })
        }
    }

    enum CodingKeys: String, CodingKey {
        case version
        case accountID = "account_id"
        case clubID = "club_id"
        case clubName = "club_name"
        case clubZone = "club_zone"
        case ownMemberID = "own_member_id"
        case members
    }
}

/// One member as the cache keeps them: the name and the next day an Add for them targets (T4).
public struct ShareRosterMember: Sendable, Equatable, Codable {
    public let memberID: String
    public let name: String
    /// Absent while they have none (T49).
    public let next: ShareRosterDay?

    enum CodingKeys: String, CodingKey {
        case memberID = "member_id"
        case name
        case next
    }
}

/// A member's next day: the occurrence an Add targets, by its id (T4), and its date in the club's
/// zone.
public struct ShareRosterDay: Sendable, Equatable, Codable {
    public let occurrenceID: String
    public let localDate: LocalDate

    public init(occurrenceID: String, localDate: LocalDate) {
        self.occurrenceID = occurrenceID
        self.localDate = localDate
    }

    enum CodingKeys: String, CodingKey {
        case occurrenceID = "occurrence_id"
        case localDate = "local_date"
    }
}

/// The cache's one file, in the app group's container: written whole, read only for the account
/// it was written for, and removed on Log out and on an account switch with every other cache
/// (T11; Q26).
public struct ShareRosterFile: Sendable {
    public let url: URL

    /// The file `share-roster.json` in `folder`, the app group's container.
    public init(folder: URL) {
        self.url = folder.appendingPathComponent("share-roster.json", isDirectory: false)
    }

    /// The cache written for `accountID`, or nil: none, another account's, another version's,
    /// or a file this build can't read.
    public func read(accountID: String) -> ShareRoster? {
        guard let roster = readAnyAccount(), roster.accountID == accountID else { return nil }
        return roster
    }

    /// The cache whichever account it was written for: the extension's first frame, drawn before
    /// it knows the account. The app keeps one only while that account is signed in (Log out and
    /// a launch with no session remove it), and the extension checks it against `/v1/me` before
    /// Add is offered.
    public func readAnyAccount() -> ShareRoster? {
        guard let data = try? Data(contentsOf: url),
            let roster = try? JSONDecoder().decode(ShareRoster.self, from: data),
            roster.version == ShareRoster.currentVersion
        else { return nil }
        return roster
    }

    /// Writes `roster` over whatever was there, readable only while the device is unlocked.
    public func write(_ roster: ShareRoster) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(roster)
        #if canImport(Darwin)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
            try data.write(to: url, options: [.atomic])
        #endif
    }

    /// Removes the file, if there is one.
    /// After a club list read for `accountID`: removes the cache once the list no longer holds
    /// its club, or when another account wrote it, so nothing of a club outlives the access that
    /// read it (spec 07; T11, T24). A list that holds it keeps it.
    public func settle(clubs: Set<String>, accountID: String) {
        guard let cached = readAnyAccount() else { return }
        if cached.accountID != accountID || !clubs.contains(cached.clubID) { remove() }
    }

    public func remove() {
        try? FileManager.default.removeItem(at: url)
    }
}
