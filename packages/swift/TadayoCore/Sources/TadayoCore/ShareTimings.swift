import Foundation

/// The last share run's timings (`docs/plans/ios-b2-spike-share.md` section 0.9;
/// `docs/TECH-DESIGN.md` section 11): each instant as milliseconds since the extension started,
/// written by the extension and then by the app that finishes its add, and shown in the Lab with
/// Copy log. Step names and numbers only: never a name, a caption, an id or a URL (T52). Spike S2
/// adds the extension's memory, the photo shared and what the conversion gave out
/// (`docs/plans/ios-b2-spike-photo.md` section 2), numbers and type names only: of what a photo
/// carries, only its pixel size and type, never another value of its metadata; a file written
/// before them reads with none of them.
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
        /// The photo couldn't be read or converted, and the extension went on: told apart from a
        /// conversion the system ended, which leaves neither this nor `converted`.
        case conversionFailed = "conversion_failed"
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

    /// A reading of the process's memory, in bytes (S2).
    public struct Memory: Sendable, Equatable, Codable {
        /// When it was read: `add`, before the conversion starts, then `converted` or
        /// `conversionFailed`.
        public let mark: Mark
        /// What the process uses now: its physical footprint.
        public let inUse: Int
        /// The most it has used since it started, which an earlier share in the same process
        /// may have set.
        public let peak: Int
        /// The most its footprint was while the photo converted, read every 10 ms, or nil when it
        /// wasn't read.
        public let sampledPeak: Int?
        /// What the system still allows it before ending it, or 0 where it gives no limit.
        public let available: Int

        public init(mark: Mark, inUse: Int, peak: Int, sampledPeak: Int? = nil, available: Int) {
            self.mark = mark
            self.inUse = inUse
            self.peak = peak
            self.sampledPeak = sampledPeak
            self.available = available
        }

        enum CodingKeys: String, CodingKey {
            case mark
            case inUse = "in_use"
            case peak
            case sampledPeak = "sampled_peak"
            case available
        }
    }

    /// The photo shared, as its header says, read before the conversion starts, so it's in the log
    /// even if the system ends the extension while converting (S2).
    public struct Original: Sendable, Equatable, Codable {
        public let width: Int
        public let height: Int
        /// Its type identifier, such as `public.heic`.
        public let type: String

        public init(width: Int, height: Int, type: String) {
            self.width = width
            self.height = height
            self.type = type
        }
    }

    /// What the conversion gave out (S2; ADR-014).
    public struct Conversion: Sendable, Equatable, Codable {
        public let width: Int
        public let height: Int
        public let contentType: String
        public let bytes: Int
        /// The metadata found in the converted file beyond what ImageIO writes of its own, by name
        /// only, or `not checked` when the file couldn't be read: none expected.
        public let left: [String]

        public init(width: Int, height: Int, contentType: String, bytes: Int, left: [String]) {
            self.width = width
            self.height = height
            self.contentType = contentType
            self.bytes = bytes
            self.left = left
        }

        enum CodingKeys: String, CodingKey {
            case width
            case height
            case contentType = "content_type"
            case bytes
            case left
        }
    }

    public let version: Int
    /// The extension's start: its process's launch when the system says it, or `viewDidLoad`.
    public let startedAt: Date
    public let start: Start
    public private(set) var entries: [Entry]
    /// The memory readings, in the order made, or nil before any.
    public private(set) var memory: [Memory]?
    public private(set) var original: Original?
    public private(set) var conversion: Conversion?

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

    /// Adds a memory reading.
    public mutating func record(_ reading: Memory) {
        memory = (memory ?? []) + [reading]
    }

    /// Keeps the photo shared, as its header says.
    public mutating func record(_ original: Original) {
        self.original = original
    }

    /// Keeps what the conversion gave out.
    public mutating func record(_ conversion: Conversion) {
        self.conversion = conversion
    }

    /// The first time `mark` was made, in milliseconds.
    public func milliseconds(_ mark: Mark) -> Int? {
        entries.first { $0.mark == mark }?.milliseconds
    }

    /// What Copy log copies: the run's start as a UTC time, so the server's lines for its upload
    /// can be found by it; one line a mark, in the order they were made; then each memory reading,
    /// the photo shared and what the conversion gave out.
    public var log: String {
        let marks = entries.map { entry in
            let source = entry.source == .app ? " (app)" : ""
            return "\(entry.mark.rawValue) \(entry.milliseconds) ms\(source)"
        }
        let readings = (memory ?? []).map { reading in
            let sampled = reading.sampledPeak.map {
                ", \(Self.mebibytes($0)) at most while converting"
            }
            let allowed =
                reading.available > 0
                ? "\(Self.mebibytes(reading.available)) more allowed" : "no allowance given"
            return "memory at \(reading.mark.rawValue): \(Self.mebibytes(reading.inUse)) in use, "
                + "\(Self.mebibytes(reading.peak)) at most so far\(sampled ?? ""), \(allowed)"
        }
        let shared = original.map { photo in
            // As doubles: a header's sizes are the photo's to give, and their product may not fit.
            let megapixels = Double(photo.width) * Double(photo.height) / 1_000_000
            return "shared: \(photo.width) × \(photo.height) \(photo.type), "
                + "\(String(format: "%.1f", megapixels)) megapixels"
        }
        let converted = conversion.map { made in
            let left = made.left.isEmpty ? "none" : made.left.joined(separator: ", ")
            return "converted to \(made.width) × \(made.height) \(made.contentType), "
                + "\(Self.mebibytes(made.bytes)); personal metadata left: \(left)"
        }
        let started = "started \(ISO8601DateFormatter().string(from: startedAt))"
        return
            (["S1 share run, v\(version), from \(start.rawValue)", started] + marks + readings
            + [shared, converted].compactMap { $0 })
            .joined(separator: "\n")
    }

    /// Bytes as MiB, to one decimal.
    private static func mebibytes(_ bytes: Int) -> String {
        String(format: "%.1f MiB", Double(bytes) / 1_048_576)
    }

    enum CodingKeys: String, CodingKey {
        case version
        case startedAt = "started_at"
        case start
        case entries
        case memory
        case original
        case conversion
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
