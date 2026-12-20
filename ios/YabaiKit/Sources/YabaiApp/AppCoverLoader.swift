import CoreGraphics
import FeatureLibrary
import FeatureLibraryCovers
import Foundation
import ImageIO

/// Platform adapter for the library's two Coil inputs. The cover controller
/// supplies the display URL, including any authorized remote fallback.
public final class AppCoverLoader: LibraryCoverImageLoader, LibraryCoverPixelSource {
  private let http: URLSession
  private let cache: DecodedCoverCache
  private let resolver: RemoteCoverCacheResolver?
  init(http: URLSession, resolver: RemoteCoverCacheResolver? = nil) {
    cache = resolver?.decoded ?? DecodedCoverCache()
    self.http = http
    self.resolver = resolver
  }

  public func cachedImage(_ request: LibraryCoverImageRequest) -> CGImage? {
    guard let file = URL(string: request.imageURL), file.isFileURL else { return nil }
    return cache.hint(file: file, width: request.size.width, height: request.size.height)
  }

  @concurrent public func load(_ request: LibraryCoverImageRequest) async throws -> CGImage? {
    try await image(request.imageURL, width: request.size.width, height: request.size.height)
  }

  private func image(_ address: String, width: Int, height: Int) async throws -> CGImage? {
    try Task.checkCancellation()
    guard let url = URL(string: address), width > 0, height > 0 else { return nil }
    if url.isFileURL {
      return try await cache.image(file: url, width: width, height: height, resolver: resolver) {
        try await self.decode(url, width: width, height: height)
      }
    }
    return try await decode(url, width: width, height: height)
  }

  private func decode(_ url: URL, width: Int, height: Int) async throws -> CGImage? {
    let source: CGImageSource?
    if url.isFileURL {
      source = CGImageSourceCreateWithURL(url as CFURL, nil)
    } else {
      let (data, response) = try await http.data(from: url)
      guard let response = response as? HTTPURLResponse, (200..<300).contains(response.statusCode)
      else { return nil }
      source = CGImageSourceCreateWithData(data as CFData, nil)
    }
    try Task.checkCancellation()
    // Coil uses Scale.FILL for both requests. ImageIO takes the longer edge
    // before applying the orientation transform, so account for rotated covers.
    guard let source,
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let w = properties[kCGImagePropertyPixelWidth] as? Int, w > 0,
      let h = properties[kCGImagePropertyPixelHeight] as? Int, h > 0
    else { return nil }
    let rotated = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
    let scale = max(Double(width) / Double(rotated ? h : w), Double(height) / Double(rotated ? w : h))
    let longestEdge = (Double(max(w, h)) * min(1, scale)).rounded(.up)
    let result = CGImageSourceCreateThumbnailAtIndex(source, 0, [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceThumbnailMaxPixelSize: longestEdge,
    ] as CFDictionary)
    try Task.checkCancellation()
    return result
  }

  @concurrent public func smallCoverPixels(imageUrl: String, width: Int, height: Int) async -> [Int32]? {
    // The pixel-source contract is nonthrowing. nil leaves the palette uncached.
    guard let image = try? await image(imageUrl, width: width, height: height) else { return nil }
    // The palette request specifies Precision.EXACT, including small originals.
    let scale = max(Double(width) / Double(image.width), Double(height) / Double(image.height))
    guard let w = Int(exactly: (Double(image.width) * scale).rounded()),
      let h = Int(exactly: (Double(image.height) * scale).rounded()),
      w > 0, h > 0, w <= Int.max / 4 / h, let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8,
        bytesPerRow: w * 4, space: space,
        bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)
    else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    guard !Task.isCancelled, let bytes = context.data else { return nil }
    // Bitmap.getPixels returns straight ARGB. Keep the context alive through the copy.
    return withExtendedLifetime(context) {
      UnsafeBufferPointer(start: bytes.assumingMemoryBound(to: UInt32.self), count: w * h).map { pixel in
        let alpha = pixel >> 24
        guard alpha > 0, alpha < 255 else { return Int32(bitPattern: pixel) }
        func channel(_ shift: Int) -> UInt32 {
          min(255, (((pixel >> shift) & 255) * 255 + alpha / 2) / alpha) << shift
        }
        return Int32(bitPattern: (alpha << 24) | channel(16) | channel(8) | channel(0))
      }
    }
  }
}
