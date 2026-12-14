import AppCore
import CoreCommon
import CoreGraphics
import CoreModel
import FeatureDownloads
import FeatureReaderComics
import Foundation
import ImageIO
import ReadiumZIPFoundation
import Testing

struct StoredComic: RemoteItemDownloadDataSource {
  let sourceType = SourceType.KAVITA
  let id: String
  let file: URL
  let beforeLookup: @Sendable () -> Void
  func supports(item: ReadableItem) -> Bool {
    item.sourceType == sourceType && item.format.isComicReaderFormat()
  }
  func storedDocumentUri(item: ReadableItem) -> URL? {
    beforeLookup()
    guard textEquals(id, item.id),
      (try? FileManager.default.attributesOfItem(atPath: file.path)[.type] as? FileAttributeType)
        == .typeRegular
    else { return nil }
    return file
  }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { storedDocumentUri(item: item) }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    ModelStringSet(items.filter { storedDocumentUri(item: $0) != nil }.map(\.id))
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    guard let url = storedDocumentUri(item: item) else { return false }
    try FileManager.default.removeItem(at: url)
    return true
  }
}

final class ComicFixture: Sendable {
  let root: URL
  let item: ReadableItem
  let file: URL
  let previews: URL
  let cache = DownloadedRemoteComicArchiveEntryCache()
  let dispatcher = DownloadedRemoteComicCacheInvalidationDispatcher()
  let scope = TaskScope()
  let source: DownloadedRemoteComicPageSource

  init(
    _ id: String, _ count: Int?, _ format: FormatType = .CBZ, ext: String = "cbz",
    persist: Bool = false, includeSource: Bool = true, beforeLookup: @escaping @Sendable () -> Void = {}
  ) throws {
    root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    file = root.appendingPathComponent("download.\(ext)")
    previews = root.appendingPathComponent("previews")
    item = .init(
      id: SourceType.KAVITA.remoteItemId(id), sourceType: .KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("library"), remoteId: id,
      title: "Downloaded Comic", format: format, pageCount: count)
    source = .init(
      cacheDirectory: root,
      remoteDownloadDataSources: includeSource ? [StoredComic(id: item.id, file: file, beforeLookup: beforeLookup)] : [],
      archiveEntryCache: cache, cacheInvalidationDispatcher: dispatcher,
      previewStore: persist ? .init(rootDirectory: previews) : nil, applicationScope: scope)
  }

  func clean() {
    scope.cancel()
    try? FileManager.default.removeItem(at: root)
  }

  func zip(_ entries: [(String, Data)]) async throws {
    let archive = try await ReadiumZIPFoundation.Archive(url: file, accessMode: .create)
    for (name, data) in entries {
      try await archive.addEntry(
        with: name, type: .file, uncompressedSize: Int64(data.count),
        compressionMethod: .deflate
      ) { position, size in
        data.subdata(in: Int(position)..<min(data.count, Int(position) + size))
      }
    }
  }

  func pages() async throws -> [[ComicPageSpec]] {
    var values: [[ComicPageSpec]] = []
    for try await value in source.observePages(item: item) { values.append(value) }
    return values
  }

  func cacheFile(_ path: String) throws -> URL {
    let url = root.appendingPathComponent(path)
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data([2]).write(to: url)
    return url
  }
}

func comicTestPNG() throws -> Data {
  let context = try #require(
    CGContext(
      data: nil, width: 32, height: 48, bitsPerComponent: 8,
      bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
  context.setFillColor(gray: 1, alpha: 1)
  context.fill(CGRect(x: 0, y: 0, width: 32, height: 48))
  let bytes = NSMutableData()
  let destination = try #require(CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil))
  CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
  try #require(CGImageDestinationFinalize(destination))
  return bytes as Data
}

// Kotlin's one-entry stored RAR 4 fixture, including header and file CRCs.
func storedComicRar(_ name: String, _ bytes: Data) -> Data {
  func le(_ number: UInt32, _ count: Int = 4) -> Data {
    Data((0..<count).map { UInt8(truncatingIfNeeded: number >> (8 * $0)) })
  }
  func crc(_ data: Data) -> UInt32 {
    var result = UInt32.max
    for byte in data {
      result ^= UInt32(byte)
      for _ in 0..<8 { result = (result >> 1) ^ (result & 1 == 0 ? 0 : 0xedb8_8320) }
    }
    return ~result
  }
  func header(_ type: UInt8, _ flags: UInt32, _ body: Data) -> Data {
    let data = Data([type]) + le(flags, 2) + le(UInt32(body.count + 7), 2) + body
    return le(crc(data), 2) + data
  }
  var result = Data([0x52, 0x61, 0x72, 0x21, 0x1a, 7, 0])
  result += header(0x73, 0, Data(count: 6))
  let size = le(UInt32(bytes.count))
  var body = size + size + Data([3]) + le(crc(bytes)) + le(0)
  body += Data([20, 0x30]) + le(UInt32(name.utf8.count), 2) + le(0x20) + Data(name.utf8)
  result += header(0x74, 0x8000, body) + bytes
  return result + Data([0xc4, 0x3d, 0x7b, 0, 0x40, 7, 0])
}
