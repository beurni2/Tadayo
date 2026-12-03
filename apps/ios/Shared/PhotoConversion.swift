import Foundation
import ImageIO
import TadayoCore
import UniformTypeIdentifiers

/// A shared photo made ready to put (ADR-014; `docs/plans/ios-b2-spike-share.md` section 0.7):
/// ImageIO's thumbnail of the source, at most 4096 pixels on its long edge and turned upright,
/// made without decoding the whole image at full size; written as JPEG at 0.85, or as PNG when it
/// was one, with no metadata at all, so no GPS, no camera and no time leave the phone. Both
/// targets compile it: the extension converts, and the app's tests check it.
enum PhotoConversion {
    static let longEdge = 4096
    static let quality = 0.85

    struct Failure: Error {}

    /// Converts the image at `source` into a new file in `folder` and says what it made. The file
    /// stays readable while it's open after the phone locks, since the background upload reads it
    /// (`completeUnlessOpen`).
    static func convert(_ source: URL, into folder: URL) throws -> SharePhoto {
        let reading = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let image = CGImageSourceCreateWithURL(source as CFURL, reading),
            CGImageSourceGetCount(image) > 0
        else { throw Failure() }
        let png = (CGImageSourceGetType(image) as String?) == UTType.png.identifier
        let thumbnail: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: longEdge,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let picture = CGImageSourceCreateThumbnailAtIndex(image, 0, thumbnail as CFDictionary)
        else { throw Failure() }
        let type = png ? UTType.png : UTType.jpeg
        let name = "photo-\(UUID().uuidString).\(png ? "png" : "jpg")"
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name, isDirectory: false)
        guard
            let destination = CGImageDestinationCreateWithURL(
                url as CFURL, type.identifier as CFString, 1, nil)
        else { throw Failure() }
        // Only the pixels: no properties copied from the source, so no EXIF, GPS or TIFF
        // dictionary is written.
        let writing: [CFString: Any] =
            png ? [:] : [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(destination, picture, writing as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: url)
            throw Failure()
        }
        do {
            try FileManager.default.setAttributes(
                [.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: url.path)
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            return SharePhoto(
                fileName: name, contentType: png ? "image/png" : "image/jpeg", byteSize: size)
        } catch {
            // No photo is left behind that no add names.
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
}
