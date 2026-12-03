import Foundation
import ImageIO
import TadayoCore
import UniformTypeIdentifiers

/// A shared photo made ready to put (ADR-014; `docs/plans/ios-b2-spike-share.md` section 0.7):
/// ImageIO's thumbnail of the source, at most 4096 pixels on its long edge and turned upright,
/// made without decoding the whole image at full size; written as JPEG at 0.85, or as PNG when it
/// was one, with no metadata at all, so no GPS, no camera and no time leave the phone. Both
/// targets compile it: the extension converts, and the app's tests check it. For spike S2
/// (`docs/plans/ios-b2-spike-photo.md` section 2) it also says what it took in, before the
/// thumbnail is made, and what it gave out, and reads the file it wrote again for any metadata
/// beyond what ImageIO writes of its own, by name only.
enum PhotoConversion {
    static let longEdge = 4096
    static let quality = 0.85

    struct Failure: Error {}

    /// The photo made, and its pixel size.
    struct Converted {
        let photo: SharePhoto
        let width: Int
        let height: Int
    }

    /// Converts the image at `source` into a new file in `folder` and says what it made. `opened`
    /// is given the source's pixel size and type, from its header, before the thumbnail is made,
    /// so it can be kept even if the system ends the process while converting. The file stays
    /// readable while it's open after the phone locks, since the background upload reads it
    /// (`completeUnlessOpen`).
    static func convert(
        _ source: URL, into folder: URL, opened: (ShareTimings.Original) -> Void = { _ in }
    ) throws -> Converted {
        let reading = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let image = CGImageSourceCreateWithURL(source as CFURL, reading),
            CGImageSourceGetCount(image) > 0
        else { throw Failure() }
        let sourceType = CGImageSourceGetType(image) as String? ?? ""
        // The pixel size only: read from the header, without decoding.
        let header = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any] ?? [:]
        opened(
            ShareTimings.Original(
                width: header[kCGImagePropertyPixelWidth] as? Int ?? 0,
                height: header[kCGImagePropertyPixelHeight] as? Int ?? 0, type: sourceType))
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
            return Converted(
                photo: SharePhoto(
                    fileName: name, contentType: png ? "image/png" : "image/jpeg", byteSize: size),
                width: picture.width, height: picture.height)
        } catch {
            // No photo is left behind that no add names.
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    /// What the conversion gave out, with the metadata left in its file at `url` (spike S2).
    static func facts(of converted: Converted, at url: URL) -> ShareTimings.Conversion {
        ShareTimings.Conversion(
            width: converted.width, height: converted.height,
            contentType: converted.photo.contentType, bytes: converted.photo.byteSize,
            left: metadataLeft(in: url))
    }

    /// The metadata the image at `url` carries beyond what ImageIO writes of its own, by name,
    /// never by value, sorted: a dictionary not on the list by its name (`{GPS}`, `{IPTC}`,
    /// `{MakerApple}`, `{ExifAux}`), a key not on the list by its dictionary and name
    /// (`{Exif}.DateTimeOriginal`, `{TIFF}.Make`), an XMP tag by its prefix and name
    /// (`XMP xmp:CreatorTool`), except Exif's and TIFF's own mirrored there, and `ProfileName`
    /// when the colour profile kept from the source isn't one of the standard ones (a camera
    /// maker's or a display's may name it). `not checked` when the file can't be read.
    static func metadataLeft(in url: URL) -> [String] {
        guard let image = CGImageSourceCreateWithURL(url as CFURL, nil),
            let read = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [String: Any]
        else { return ["not checked"] }
        var left = Set<String>()
        for (key, value) in read {
            if let dictionary = value as? [String: Any] {
                guard let allowed = imageIOs[key] else {
                    left.insert(key)
                    continue
                }
                for name in dictionary.keys where !allowed.contains(name) {
                    left.insert("\(key).\(name)")
                }
            } else if key == kCGImagePropertyProfileName as String {
                if !standardProfiles.contains(value as? String ?? "") { left.insert(key) }
            } else if imageIOs[""]?.contains(key) != true {
                left.insert(key)
            }
        }
        let tags =
            CGImageSourceCopyMetadataAtIndex(image, 0, nil).flatMap {
                CGImageMetadataCopyTags($0) as? [CGImageMetadataTag]
            } ?? []
        for tag in tags {
            let prefix = CGImageMetadataTagCopyPrefix(tag) as String? ?? ""
            let name = CGImageMetadataTagCopyName(tag) as String? ?? ""
            let mirrored = xmpMirrors[prefix].flatMap { imageIOs[$0]?.contains(name) } ?? false
            if !mirrored { left.insert("XMP \(prefix):\(name)") }
        }
        return left.sorted()
    }

    /// What ImageIO writes of its own into a file made from pixels alone, by dictionary (`""` for
    /// the top level): sizes, colour, orientation, resolution and the format's own fields. Nothing
    /// here says where, when or with what a photo was taken, or by whom. The profile's name is
    /// checked on its own (`standardProfiles`).
    private static let imageIOs: [String: Set<String>] = [
        "": names(
            kCGImagePropertyPixelWidth, kCGImagePropertyPixelHeight, kCGImagePropertyColorModel,
            kCGImagePropertyDepth, kCGImagePropertyOrientation, kCGImagePropertyDPIWidth,
            kCGImagePropertyDPIHeight, kCGImagePropertyHasAlpha,
            kCGImagePropertyIsFloat, kCGImagePropertyIsIndexed, kCGImagePropertyPrimaryImage,
            kCGImagePropertyFileSize),
        kCGImagePropertyJFIFDictionary as String: names(
            kCGImagePropertyJFIFVersion, kCGImagePropertyJFIFXDensity,
            kCGImagePropertyJFIFYDensity, kCGImagePropertyJFIFDensityUnit,
            kCGImagePropertyJFIFIsProgressive),
        kCGImagePropertyExifDictionary as String: names(
            kCGImagePropertyExifPixelXDimension, kCGImagePropertyExifPixelYDimension,
            kCGImagePropertyExifColorSpace, kCGImagePropertyExifVersion),
        kCGImagePropertyTIFFDictionary as String: names(
            kCGImagePropertyTIFFOrientation, kCGImagePropertyTIFFXResolution,
            kCGImagePropertyTIFFYResolution, kCGImagePropertyTIFFResolutionUnit,
            kCGImagePropertyTIFFCompression, kCGImagePropertyTIFFPhotometricInterpretation),
        kCGImagePropertyPNGDictionary as String: names(
            kCGImagePropertyPNGInterlaceType, kCGImagePropertyPNGXPixelsPerMeter,
            kCGImagePropertyPNGYPixelsPerMeter, kCGImagePropertyPNGsRGBIntent,
            kCGImagePropertyPNGGamma, kCGImagePropertyPNGChromaticities,
            kCGImagePropertyPNGCompressionFilter),
    ]

    /// The colour profiles a photo's pixels keep that say nothing of who made it: an iPhone's
    /// camera and screenshots, sRGB, and the grey that ImageIO gives a grey image. Any other is
    /// named, never shown.
    private static let standardProfiles: Set<String> = [
        "Display P3", "sRGB IEC61966-2.1", "Generic Gray Gamma 2.2 Profile",
    ]

    /// The XMP prefixes ImageIO mirrors Exif's and TIFF's fields under, and their dictionaries.
    private static let xmpMirrors = [
        "exif": kCGImagePropertyExifDictionary as String,
        "exifEX": kCGImagePropertyExifDictionary as String,
        "tiff": kCGImagePropertyTIFFDictionary as String,
    ]

    private static func names(_ keys: CFString...) -> Set<String> {
        Set(keys.map { $0 as String })
    }
}
