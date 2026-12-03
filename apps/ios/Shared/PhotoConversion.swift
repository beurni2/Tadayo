import Foundation
import ImageIO
import TadayoCore
import UniformTypeIdentifiers

/// A shared photo made ready to put (ADR-014; `docs/plans/ios-b2-spike-share.md` section 0.7):
/// ImageIO's thumbnail of the source, at most 4096 pixels on its long edge and turned upright,
/// made without decoding the whole image at full size; written as JPEG at 0.85, or as PNG when it
/// was one, with no metadata at all, so no GPS, no camera and no time leave the phone. Both
/// targets compile it: the extension converts, and the app's tests check it. For spike S2
/// (`docs/plans/ios-b2-spike-photo.md` section 2) it also says what it took in and gave out, and
/// reads the file it wrote again for any personal metadata left, by name only.
enum PhotoConversion {
    static let longEdge = 4096
    static let quality = 0.85

    struct Failure: Error {}

    /// The photo made, and what went in and came out.
    struct Converted {
        let photo: SharePhoto
        let facts: ShareTimings.Conversion
    }

    /// Converts the image at `source` into a new file in `folder` and says what it made. The file
    /// stays readable while it's open after the phone locks, since the background upload reads it
    /// (`completeUnlessOpen`).
    static func convert(_ source: URL, into folder: URL) throws -> Converted {
        let reading = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let image = CGImageSourceCreateWithURL(source as CFURL, reading),
            CGImageSourceGetCount(image) > 0
        else { throw Failure() }
        let sourceType = CGImageSourceGetType(image) as String? ?? ""
        // The pixel size only: read from the header, without decoding.
        let header = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any] ?? [:]
        let png = sourceType == UTType.png.identifier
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
            let contentType = png ? "image/png" : "image/jpeg"
            return Converted(
                photo: SharePhoto(fileName: name, contentType: contentType, byteSize: size),
                facts: ShareTimings.Conversion(
                    sourceWidth: header[kCGImagePropertyPixelWidth] as? Int ?? 0,
                    sourceHeight: header[kCGImagePropertyPixelHeight] as? Int ?? 0,
                    sourceType: sourceType, width: picture.width, height: picture.height,
                    contentType: contentType, bytes: size, left: personalMetadata(in: url)))
        } catch {
            // No photo is left behind that no add names.
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    /// The personal metadata the image at `url` carries, by name, never by value: a place (GPS),
    /// IPTC's or Apple's maker notes, the times taken and digitised, the lens and the body's serial
    /// (Exif), and the camera, its software and a time (TIFF). The pixel size and colour space
    /// ImageIO writes of its own aren't personal, so they aren't named.
    static func personalMetadata(in url: URL) -> [String] {
        guard let image = CGImageSourceCreateWithURL(url as CFURL, nil),
            let read = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any]
        else { return ["unreadable"] }
        let exif = read[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        let tiff = read[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        let found: [(String, Bool)] = [
            ("GPS", read[kCGImagePropertyGPSDictionary] != nil),
            ("IPTC", read[kCGImagePropertyIPTCDictionary] != nil),
            ("maker notes", read[kCGImagePropertyMakerAppleDictionary] != nil),
            ("Exif time taken", exif[kCGImagePropertyExifDateTimeOriginal] != nil),
            ("Exif time digitised", exif[kCGImagePropertyExifDateTimeDigitized] != nil),
            ("Exif lens", exif[kCGImagePropertyExifLensModel] != nil),
            ("Exif body serial", exif[kCGImagePropertyExifBodySerialNumber] != nil),
            ("TIFF make", tiff[kCGImagePropertyTIFFMake] != nil),
            ("TIFF model", tiff[kCGImagePropertyTIFFModel] != nil),
            ("TIFF software", tiff[kCGImagePropertyTIFFSoftware] != nil),
            ("TIFF time", tiff[kCGImagePropertyTIFFDateTime] != nil),
        ]
        return found.filter(\.1).map(\.0)
    }
}
