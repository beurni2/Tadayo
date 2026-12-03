import Foundation

/// The last share run's timings (`docs/plans/ios-b2-spike-share.md` section 0.9;
/// `docs/TECH-DESIGN.md` section 11): each instant as milliseconds since the extension started,
/// written by the extension and then by the app that finishes its add, and shown in the Lab with
/// Copy log. Step names and numbers only: never a name, a caption, an id or a URL (T52).
public struct ShareTimings: Sendable, Equatable, Codable {
    /// The file's shape. A file of another version reads as none.
    public static let currentVersion = 1

    /// An instant the spike measures, in the order a run meets them.
    public enum Mark: String, Sendable, Equatable, Codable, CaseIterable {
        case viewDidLoad = "view_did_load"
        case cacheRead = "cache_read"
        case viewDidAppear = "view_did_appear"
        /// The choices are on screen: the 500 ms budget's end.
        case firstFrame = "first_frame"
        case membersAnswered = "members_answered"
        case add
        case converted
        case reserved
        case uploadCreated = "upload_created"
        case putStarted = "put_started"
        case putFinished = "put_finished"
        /// The `PUT` ended without a 2xx: `completeUpload` says whether the bytes are in storage.
        case putFailed = "put_failed"
        case uploadCompleted = "upload_completed"
        case ready
        case added
        case kept
        case sheetClosed = "sheet_closed"
        /// The system woke the app for the background session's events.
        case backgroundEnded = "background_ended"
    }

    /// What the run's zero is.
    public enum Start: String, Sendable, Equatable, Codable {
        /// The extension's process started, as the system says it.
        case launch
        /// The system didn't say it within a few seconds of `viewDidLoad`, so `viewDidLoad` is.
        case viewDidLoad = "view_did_load"
    }

    /// Which process made a mark.
    public enum Source: String, Sendable, Equatable, Codable {
        case share
        case app
    }

    public struct Entry: Sendable, Equatable, Codable {
        public let mark: Mark
        public let milliseconds: Int
        public let source: Source
    }

    public let version: Int
    /// The extension's start: its process's launch when the system says it, or `viewDidLoad`.
    public let startedAt: Date
    public let start: Start
    public private(set) var entries: [Entry]

    public init(startedAt: Date, start: Start) {
        version = Self.currentVersion
        self.startedAt = startedAt
        self.start = start
        entries = []
    }

    /// Records `mark` at `date`, as milliseconds since the start (never below zero).
    public mutating func mark(_ mark: Mark, at date: Date, by source: Source = .share) {
        let milliseconds = Int(max(0, (date.timeIntervalSince(startedAt) * 1000).rounded(.down)))
        entries.append(Entry(mark: mark, milliseconds: milliseconds, source: source))
    }

    /// The first time `mark` was made, in milliseconds.
    public func milliseconds(_ mark: Mark) -> Int? {
        entries.first { $0.mark == mark }?.milliseconds
    }

    /// What Copy log copies: one line a mark, in the order they were made.
    public var log: String {
        let lines = entries.map { entry in
            let source = entry.source == .app ? " (app)" : ""
            return "\(entry.mark.rawValue) \(entry.milliseconds) ms\(source)"
        }
        return (["S1 share run, v\(version), from \(start.rawValue)"] + lines)
            .joined(separator: "\n")
    }

    enum CodingKeys: String, CodingKey {
        case version
        case startedAt = "started_at"
        case start
        case entries
    }
}

/// The timings' one file in the app group's container: the last run only, with complete file
/// protection, and removed with what an account left on Log out (T11).
public struct ShareTimingsFile: Sendable {
    public let url: URL

    public init(folder: URL) {
        url = folder.appendingPathComponent("share-timings.json", isDirectory: false)
    }

    public func read() -> ShareTimings? {
        guard let data = try? Data(contentsOf: url),
            let timings = try? JSONDecoder().decode(ShareTimings.self, from: data),
            timings.version == ShareTimings.currentVersion
        else { return nil }
        return timings
    }

    public func write(_ timings: ShareTimings) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(timings)
        #if canImport(Darwin)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
        #else
            try data.write(to: url, options: [.atomic])
        #endif
    }

    public func remove() {
        try? FileManager.default.removeItem(at: url)
    }
}
