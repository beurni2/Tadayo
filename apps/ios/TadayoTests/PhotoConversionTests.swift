import CoreGraphics
import ImageIO
import TadayoCore
import UniformTypeIdentifiers
import XCTest

@testable import Tadayo

/// The share extension's photo conversion (ADR-014; `docs/plans/ios-b2-spike-share.md` sections
/// 0.7 and 3), on photos made here: a 48-megapixel JPEG taken on its side, with a place in its GPS
/// dictionary, the time it was taken in its Exif dictionary and the camera in its TIFF
/// dictionary, comes out upright, 4096 pixels on its long edge, JPEG, with none of the three; a
/// PNG stays a PNG, at its own size. For spike S2 (`docs/plans/ios-b2-spike-photo.md` section 3),
/// each gives the source's size and type before converting and says what it gave out, and the
/// check for metadata left names the three in the source and finds nothing in what comes out; a
/// Display P3 photo leaves nothing, and another colour profile, kept, is named.
final class PhotoConversionTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(
            path: "photo-conversion-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testALargePhotoComesOutUprightAt4096AsJPEGWithNoPlace() throws {
        let source = try write(
            width: 8000, height: 6000, type: .jpeg,
            properties: [
                kCGImagePropertyOrientation: 6,
                kCGImagePropertyGPSDictionary: [
                    kCGImagePropertyGPSLatitude: 38.9, kCGImagePropertyGPSLatitudeRef: "N",
                    kCGImagePropertyGPSLongitude: 77.0, kCGImagePropertyGPSLongitudeRef: "W",
                ],
                kCGImagePropertyExifDictionary: [
                    kCGImagePropertyExifDateTimeOriginal: "2026:11:28 09:41:00"
                ],
                kCGImagePropertyTIFFDictionary: [
                    kCGImagePropertyTIFFMake: "Example", kCGImagePropertyTIFFModel: "Camera 1",
                ],
            ])
        let written = try properties(of: source)
        XCTAssertNotNil(written[kCGImagePropertyGPSDictionary])
        let exif = written[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertEqual(
            exif?[kCGImagePropertyExifDateTimeOriginal] as? String, "2026:11:28 09:41:00")
        let tiff = written[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        XCTAssertEqual(tiff?[kCGImagePropertyTIFFMake] as? String, "Example")
        XCTAssertEqual(tiff?[kCGImagePropertyTIFFModel] as? String, "Camera 1")
        // The check names what the source carries: its place, the time it was taken and the
        // camera, by name only.
        let inSource = Set(PhotoConversion.metadataLeft(in: source))
        XCTAssertTrue(
            inSource.isSuperset(of: [
                "{GPS}", "{Exif}.DateTimeOriginal", "{TIFF}.Make", "{TIFF}.Model",
            ]),
            "\(inSource.sorted())")
        // ImageIO mirrors them as XMP tags too, which the check reads and names.
        XCTAssertTrue(inSource.contains { $0.hasPrefix("XMP ") }, "\(inSource.sorted())")

        var opened: [ShareTimings.Original] = []
        let converted = try PhotoConversion.convert(source, into: folder) { opened.append($0) }
        let photo = converted.photo

        let file = folder.appending(path: photo.fileName)
        let original = ShareTimings.Original(
            width: 8000, height: 6000, type: UTType.jpeg.identifier)
        XCTAssertEqual(opened, [original])
        XCTAssertEqual(photo.contentType, "image/jpeg")
        XCTAssertTrue(photo.fileName.hasSuffix(".jpg"))
        XCTAssertEqual(photo.byteSize, try file.resourceValues(forKeys: [.fileSizeKey]).fileSize)
        XCTAssertEqual(
            PhotoConversion.facts(of: converted, at: file),
            ShareTimings.Conversion(
                width: 3072, height: 4096, contentType: "image/jpeg", bytes: photo.byteSize,
                left: []),
            try profile(of: file))
        let image = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetType(image) as String?, UTType.jpeg.identifier)
        let read = try properties(of: file)
        // Turned upright: the side-on 8000 by 6000 is 3072 wide and 4096 high.
        XCTAssertEqual(read[kCGImagePropertyPixelWidth] as? Int, 3072)
        XCTAssertEqual(read[kCGImagePropertyPixelHeight] as? Int, 4096)
        XCTAssertNil(read[kCGImagePropertyGPSDictionary])
        // ImageIO may write an Exif or TIFF dictionary of its own (the pixel size, the colour
        // space), but never the time taken or the camera.
        let readExif = read[kCGImagePropertyExifDictionary] as? [CFString: Any]
        XCTAssertNil(readExif?[kCGImagePropertyExifDateTimeOriginal])
        let readTIFF = read[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        XCTAssertNil(readTIFF?[kCGImagePropertyTIFFMake])
        XCTAssertNil(readTIFF?[kCGImagePropertyTIFFModel])
        XCTAssertEqual(read[kCGImagePropertyOrientation] as? Int ?? 1, 1)
    }

    func testAPNGStaysAPNGAtItsOwnSize() throws {
        let source = try write(width: 600, height: 400, type: .png, properties: [:])

        var opened: [ShareTimings.Original] = []
        let converted = try PhotoConversion.convert(source, into: folder) { opened.append($0) }
        let photo = converted.photo

        let file = folder.appending(path: photo.fileName)
        XCTAssertEqual(
            opened, [ShareTimings.Original(width: 600, height: 400, type: UTType.png.identifier)])
        XCTAssertEqual(photo.contentType, "image/png")
        XCTAssertTrue(photo.fileName.hasSuffix(".png"))
        XCTAssertEqual(
            PhotoConversion.facts(of: converted, at: file),
            ShareTimings.Conversion(
                width: 600, height: 400, contentType: "image/png", bytes: photo.byteSize, left: []),
            try profile(of: file))
        let image = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetType(image) as String?, UTType.png.identifier)
        let read = try properties(of: file)
        XCTAssertEqual(read[kCGImagePropertyPixelWidth] as? Int, 600)
        XCTAssertEqual(read[kCGImagePropertyPixelHeight] as? Int, 400)
    }

    /// An iPhone's photo is in Display P3, which the converted file keeps and the check passes.
    func testADisplayP3PhotoLeavesNothing() throws {
        let source = try write(
            width: 1200, height: 900, type: .jpeg, properties: [:], space: CGColorSpace.displayP3)

        let converted = try PhotoConversion.convert(source, into: folder)

        let file = folder.appending(path: converted.photo.fileName)
        XCTAssertEqual(
            try properties(of: file)[kCGImagePropertyProfileName] as? String, "Display P3")
        XCTAssertEqual(PhotoConversion.metadataLeft(in: file), [], try profile(of: file))
    }

    /// The source's colour profile is kept, so the pixels' colours stay right: one that isn't
    /// standard is named, since a camera maker's or a display's may say whose it was.
    func testAnotherColourProfileIsNamed() throws {
        let source = try write(
            width: 600, height: 400, type: .jpeg, properties: [:], space: CGColorSpace.adobeRGB1998)

        let converted = try PhotoConversion.convert(source, into: folder)

        let file = folder.appending(path: converted.photo.fileName)
        XCTAssertTrue(
            PhotoConversion.metadataLeft(in: file).contains("ProfileName"), try profile(of: file))
    }

    func testWhatIsntAnImageIsRefused() throws {
        let source = folder.appending(path: "not-a-photo.jpg")
        try Data("not a photo".utf8).write(to: source)
        XCTAssertThrowsError(try PhotoConversion.convert(source, into: folder))
        // What can't be read is never said to hold nothing.
        XCTAssertEqual(PhotoConversion.metadataLeft(in: source), ["not checked"])
    }

    /// A photo of `width` by `height` in grey shades, in the colour space named `space`, written
    /// as `type` with `properties`.
    private func write(
        width: Int, height: Int, type: UTType, properties: [CFString: Any],
        space: CFString = CGColorSpace.genericGrayGamma2_2
    ) throws -> URL {
        let colours = try XCTUnwrap(CGColorSpace(name: space))
        let grey = colours.model == .monochrome
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: colours,
                bitmapInfo: grey
                    ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(gray: 0.5, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(gray: 0.1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width / 3, height: height / 4))
        let picture = try XCTUnwrap(context.makeImage())
        let url = folder.appending(
            path: "source-\(UUID().uuidString).\(type == .png ? "png" : "jpg")")
        let destination = try XCTUnwrap(
            CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, picture, properties as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    /// The file's colour profile and what the check finds, for a failure's message.
    private func profile(of url: URL) throws -> String {
        let name = try properties(of: url)[kCGImagePropertyProfileName] as? String ?? "none"
        return "profile \(name); left \(PhotoConversion.metadataLeft(in: url))"
    }

    private func properties(of url: URL) throws -> [CFString: Any] {
        let image = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any])
    }
}
