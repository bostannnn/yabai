import CoreGraphics
import CoreModel
import Foundation
import ImageIO

public struct LibraryCoverThumbnailError: Error, LocalizedError {
  public let message: String
  public var errorDescription: String? { message }
}
private let THUMBNAIL_QUALITY = 95

public final class LibraryCoverThumbnailGenerator: Sendable {
  public init() {}
  @concurrent public func ensureThumbnail(
    sourceFile: URL, destinationFile: URL, variant: LibraryCoverVariant
  ) async throws -> URL? {
    try Task.checkCancellation()
    guard isNonemptyCoverFile(sourceFile) else { return nil }
    if isNonemptyCoverFile(destinationFile) { return destinationFile }
    guard let source = CGImageSourceCreateWithURL(sourceFile as CFURL, nil),
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
      let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue,
      width > 0, height > 0
    else { return nil }
    let sample = calculateInSampleSize(
      sourceWidth: width, sourceHeight: height, targetWidth: variant.width,
      targetHeight: variant.height)
    let decoded: CGImage?
    if sample == 1 {
      decoded = CGImageSourceCreateImageAtIndex(source, 0, nil)
    } else {
      decoded = CGImageSourceCreateThumbnailAtIndex(
        source, 0,
        [
          kCGImageSourceCreateThumbnailFromImageAlways: true,
          kCGImageSourceCreateThumbnailWithTransform: false,
          kCGImageSourceThumbnailMaxPixelSize: Int(
            ceil(Double(max(width, height)) / Double(sample))),
        ] as CFDictionary)
    }
    guard let decoded else { return nil }
    let scaled = try scaleToFit(decoded, maxWidth: variant.width, maxHeight: variant.height)
    try await writeFileAtomically(
      destination: destinationFile, targetDescription: "library \(variant.fileKey) thumbnail"
    ) { temporaryFile in
      guard
        let destination = CGImageDestinationCreateWithURL(
          temporaryFile as CFURL, "public.jpeg" as CFString, 1, nil)
      else {
        throw LibraryCoverThumbnailError(message: "Unable to encode \(variant.fileKey) thumbnail.")
      }
      CGImageDestinationAddImage(
        destination, scaled,
        [kCGImageDestinationLossyCompressionQuality: Double(THUMBNAIL_QUALITY) / 100]
          as CFDictionary)
      guard CGImageDestinationFinalize(destination) else {
        throw LibraryCoverThumbnailError(message: "Unable to encode \(variant.fileKey) thumbnail.")
      }
    }
    return isNonemptyCoverFile(destinationFile) ? destinationFile : nil
  }
  internal func calculateInSampleSize(
    sourceWidth: Int, sourceHeight: Int, targetWidth: Int, targetHeight: Int
  ) -> Int {
    var sampleSize = 1
    var currentWidth = sourceWidth
    var currentHeight = sourceHeight
    while currentWidth / 2 >= targetWidth && currentHeight / 2 >= targetHeight {
      sampleSize *= 2
      currentWidth /= 2
      currentHeight /= 2
    }
    return max(1, sampleSize)
  }
  internal func scaleToFit(_ image: CGImage, maxWidth: Int, maxHeight: Int) throws -> CGImage {
    if image.width <= maxWidth && image.height <= maxHeight { return image }
    let scale = min(Float(maxWidth) / Float(image.width), Float(maxHeight) / Float(image.height))
    let width = clamped(Int(floor(Double(Float(image.width) * scale) + 0.5)), 1, maxWidth)
    let height = clamped(Int(floor(Double(Float(image.height) * scale) + 0.5)), 1, maxHeight)
    guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
        space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else {
      throw LibraryCoverThumbnailError(message: "Unable to scale thumbnail.")
    }
    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let result = context.makeImage() else {
      throw LibraryCoverThumbnailError(message: "Unable to scale thumbnail.")
    }
    return result
  }
}
