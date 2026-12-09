import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import ImageIO

public struct ComicPageImageDecodeOptions: Hashable, Sendable {
  public let maxLongEdge: Int
  public let maxPixelCount: Int
  public init(maxLongEdge: Int = 4096, maxPixelCount: Int = 16_000_000) throws {
    guard maxLongEdge > 0 else { throw ComicReaderError.invalidArgument("maxLongEdge must be > 0") }
    guard maxPixelCount > 0 else {
      throw ComicReaderError.invalidArgument("maxPixelCount must be > 0")
    }
    self.maxLongEdge = maxLongEdge
    self.maxPixelCount = maxPixelCount
  }
  private init(validEdge: Int, pixels: Int) {
    maxLongEdge = validEdge
    maxPixelCount = pixels
  }
  public static let `default` = Self(validEdge: 4096, pixels: 16_000_000)
}
public enum ComicPageLoaderCacheSizing {
  public static let METADATA_CACHE_ENTRIES = 256
  public static let VISIBLE_LOAD_CONCURRENCY = 3
  public static let METADATA_LOAD_CONCURRENCY = 3
  public static let PREFETCH_LOAD_CONCURRENCY = 2
  public static let PREVIEW_LOAD_CONCURRENCY = 2
  public static let PREVIEW_PREFETCH_CONCURRENCY = 1
  public static let defaultMaxMemoryBytes: Int64 = 512 * 1024 * 1024
  public static func bitmapCacheBytes(maxMemoryBytes: Int64 = defaultMaxMemoryBytes) -> Int {
    Int(clamped(maxMemoryBytes / 8, 16 * 1024 * 1024, 96 * 1024 * 1024))
  }
  public static func previewCacheBytes(maxMemoryBytes: Int64 = defaultMaxMemoryBytes) -> Int {
    Int(clamped(maxMemoryBytes / 32, 4 * 1024 * 1024, 24 * 1024 * 1024))
  }
  public static func previewByteCacheBytes(maxMemoryBytes: Int64 = defaultMaxMemoryBytes) -> Int {
    Int(clamped(maxMemoryBytes / 64, 2 * 1024 * 1024, 16 * 1024 * 1024))
  }
  public static func pageByteCacheBytes(maxMemoryBytes: Int64 = defaultMaxMemoryBytes) -> Int {
    Int(clamped(maxMemoryBytes / 32, 8 * 1024 * 1024, 32 * 1024 * 1024))
  }
}
public func comicPageBitmapCacheEntryBytes(image: CGImage) -> Int {
  Int(min(Int64(image.width) * Int64(image.height) * 4, Int64(Int32.max)))
}
public func comicPagePreviewCacheEntryBytes(image: CGImage) -> Int {
  comicPageBitmapCacheEntryBytes(image: image)
}
public func decodeComicPageMetadata(bytes: Data) -> ComicPageMetadata? {
  guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
    let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
    let w = props[kCGImagePropertyPixelWidth] as? NSNumber,
    let h = props[kCGImagePropertyPixelHeight] as? NSNumber,
    w.intValue > 0, h.intValue > 0
  else { return nil }
  return .init(width: w.intValue, height: h.intValue)
}
public func comicPageBitmapSampleSize(width: Int, height: Int, options: ComicPageImageDecodeOptions)
  -> Int
{
  if width <= 0 || height <= 0 { return 1 }
  var sample = 1
  while true {
    let w = ceil(Double(width) / Double(sample))
    let h = ceil(Double(height) / Double(sample))
    if max(w, h) <= Double(options.maxLongEdge)
      && min(w * h, Double(Int32.max)) <= Double(options.maxPixelCount)
    {
      return sample
    }
    sample *= 2
  }
}
public func comicPagePreviewSampleSize(width: Int, height: Int, options: ComicPagePreviewOptions)
  throws -> Int
{
  comicPageBitmapSampleSize(
    width: width, height: height,
    options: try .init(maxLongEdge: options.targetLongEdge, maxPixelCount: options.maxPixelCount))
}
private func decode(_ bytes: Data, bounds: ComicPageMetadata, sample: Int) -> CGImage? {
  guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return nil }
  let cache: [CFString: Any] = [kCGImageSourceShouldCacheImmediately: true]
  if sample == 1 { return CGImageSourceCreateImageAtIndex(source, 0, cache as CFDictionary) }
  return CGImageSourceCreateThumbnailAtIndex(
    source, 0,
    [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: false,
      kCGImageSourceThumbnailMaxPixelSize: Int(
        ceil(Double(max(bounds.width, bounds.height)) / Double(sample))),
      kCGImageSourceShouldCacheImmediately: true,
    ] as CFDictionary)
}
public func decodeComicPageImage(bytes: Data, options: ComicPageImageDecodeOptions = .default)
  -> ComicPageLoadResult?
{
  guard let b = decodeComicPageMetadata(bytes: bytes),
    let image = decode(
      bytes, bounds: b,
      sample: comicPageBitmapSampleSize(width: b.width, height: b.height, options: options))
  else { return nil }
  return .success(image)
}
public func decodeComicPagePreview(bytes: Data, options: ComicPagePreviewOptions = .default) throws
  -> ComicPagePreviewResult?
{
  guard let b = decodeComicPageMetadata(bytes: bytes),
    let image = decode(
      bytes, bounds: b,
      sample: try comicPagePreviewSampleSize(width: b.width, height: b.height, options: options))
  else { return nil }
  return .success(image)
}
public func decodeComicPagePreviewBytes(bytes: Data, options: ComicPagePreviewOptions = .default)
  throws -> Data?
{
  guard let image = try decodeComicPagePreview(bytes: bytes, options: options)?.image else {
    return nil
  }
  let data = NSMutableData()
  guard let destination = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil)
  else { return nil }
  CGImageDestinationAddImage(
    destination, image, [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary)
  return CGImageDestinationFinalize(destination) && data.length > 0 ? data as Data : nil
}
