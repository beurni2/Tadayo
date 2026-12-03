import Foundation

/// The adds the share extension started, kept in the app group's container so that the app can
/// finish one whose sheet closed first (`docs/plans/ios-b2-spike-share.md` section 0.8): one file
/// per add, with its photo beside it, read only for the account it was made for. Each file is
/// written whole, so the extension and the app can each save the same add: an older stage written
/// over a newer one only repeats calls whose keys replay the same answers (T19). Complete file
/// protection on the device; removed with the other caches on Log out (T11).
public struct ShareQueue: Sendable {
    public let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// Where an add's photo is kept.
    public func photoURL(_ photo: SharePhoto) -> URL {
        folder.appendingPathComponent(photo.fileName, isDirectory: false)
    }

    /// `accountID`'s adds, oldest first. A file this build can't read is left out.
    public func items(accountID: String) -> [ShareAddItem] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return
            names
            .filter { $0.hasSuffix(Self.suffix) }
            .compactMap { name in
                guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else {
                    return nil
                }
                return try? JSONDecoder().decode(ShareAddItem.self, from: data)
            }
            .filter { $0.accountID == accountID }
            .sorted { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }
    }

    /// The add whose id is `id` (a background upload's task names its add by it), or nil: none,
    /// a file this build can't read, or an id that isn't a file's name.
    public func item(id: String) -> ShareAddItem? {
        guard !id.isEmpty, !id.contains("/"), !id.hasPrefix("."),
            let data = try? Data(contentsOf: folder.appendingPathComponent(id + Self.suffix))
        else { return nil }
        return try? JSONDecoder().decode(ShareAddItem.self, from: data)
    }

    /// Writes `item` whole, in place of any earlier copy of it.
    public func save(_ item: ShareAddItem) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(item)
        #if canImport(Darwin)
            try data.write(to: url(item), options: [.atomic, .completeFileProtection])
        #else
            try data.write(to: url(item), options: [.atomic])
        #endif
    }

    /// Removes `item` and its photo.
    public func remove(_ item: ShareAddItem) {
        try? FileManager.default.removeItem(at: url(item))
        try? FileManager.default.removeItem(at: photoURL(item.photo))
    }

    /// Removes every add and photo, whoever's they are (Log out, an account switch).
    public func removeAll() {
        try? FileManager.default.removeItem(at: folder)
    }

    func url(_ item: ShareAddItem) -> URL {
        folder.appendingPathComponent(item.id + Self.suffix, isDirectory: false)
    }

    public static let suffix = ".share-add.json"
}
