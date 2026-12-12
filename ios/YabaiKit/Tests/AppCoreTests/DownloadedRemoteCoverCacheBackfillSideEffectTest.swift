@testable import AppCore
import CoreCommon
import CoreGraphics
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureLibraryCovers
import FeatureReaderCore
import Foundation
import ImageIO
import ReadiumZIPFoundation
import Synchronization
import Testing
import UniformTypeIdentifiers

final class CoverDirectory: Sendable {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  var cache: URL { root.appendingPathComponent("cache") }
  var files: URL { root.appendingPathComponent("files") }
  init() throws {
    try FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
  }
  deinit { try? FileManager.default.removeItem(at: root) }

  func archive(_ url: URL, _ entries: [(String, Data)]) async throws {
    let archive = try await ReadiumZIPFoundation.Archive(url: url, accessMode: .create)
    for (name, bytes) in entries {
      try await archive.addEntry(with: name, type: .file, uncompressedSize: Int64(bytes.count),
                                 compressionMethod: .deflate) { position, size in
        bytes.subdata(in: Int(position)..<min(bytes.count, Int(position) + size))
      }
    }
  }
}

func downloadedCoverBytes() throws -> Data {
  let context = try #require(CGContext(data: nil, width: 6, height: 9, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
  context.setFillColor(red: 0, green: 1, blue: 0, alpha: 1)
  context.fill(CGRect(x: 0, y: 0, width: 6, height: 9))
  let bytes = NSMutableData()
  let output = try #require(CGImageDestinationCreateWithData(bytes, UTType.jpeg.identifier as CFString, 1, nil))
  CGImageDestinationAddImage(output, try #require(context.makeImage()),
    [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
  try #require(CGImageDestinationFinalize(output))
  return bytes as Data
}

private struct StoredDocumentDownloadDataSource: RemoteItemDownloadDataSource {
  let sourceType: SourceType
  let id: String
  let uri: URL
  func storedDocumentUri(item: ReadableItem) -> URL? { textEquals(item.id, id) ? uri : nil }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { storedDocumentUri(item: item) }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    ModelStringSet(items.filter { textEquals($0.id, id) }.map(\.id))
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}

private final class FakeDownloadedPdfCoverRenderer: DownloadedPdfCoverRenderer {
  let requestedUris = Mutex<[URL]>([])
  let bytes: Data?
  init(_ bytes: Data? = nil) { self.bytes = bytes }
  func coverBytes(uri: URL) async throws -> Data? {
    requestedUris.withLock { $0.append(uri) }
    return bytes
  }
}

struct DownloadedRemoteCoverCacheBackfillSideEffectTest {
  let dir: CoverDirectory
  let reader = ReaderWorkCoordinator(openingGraceMillis: 0, backgroundRetryDelayMillis: 1)
  let scope = TaskScope()
  init() throws { dir = try CoverDirectory() }

  private func downloaded(_ key: String, _ title: String, _ format: FormatType) -> ReadableItem {
    let id = key == "active" ? "chapter-reader-active" : "chapter-" + key
    return ReadableItem(id: SourceType.KAVITA.remoteItemId(id), sourceType: .KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("library-1"), remoteId: id, remoteFileType: "series-1",
      title: title, format: format, coverUrl: chapterURL + key + "&apiKey=secret")
  }

  private func document(_ item: ReadableItem) -> URL {
    dir.cache.appendingPathComponent("downloaded-cover-backfill." + rootLower(item.format.rawValue))
  }

  private func cached(_ item: ReadableItem) -> URL {
    dir.files.appendingPathComponent(KAVITA_COVER_DIRECTORY_NAME)
      .appendingPathComponent(item.remoteCacheFileName(extension: "cover"))
  }

  private func backfiller(_ item: ReadableItem, pdf: any DownloadedPdfCoverRenderer = FakeDownloadedPdfCoverRenderer(),
                          legacy: [String] = []) -> DownloadedRemoteCoverCacheBackfiller {
    .init(cacheDirectory: dir.cache,
      remoteDownloadDataSources: [StoredDocumentDownloadDataSource(
        sourceType: item.sourceType, id: item.id, uri: document(item))],
      coverStore: PersistentRemoteCoverStore(filesDirectory: dir.files, cacheDirectory: dir.cache),
      coverAccess: [.KAVITA: TestCoverAccess(legacy: legacy)],
      pdfCoverRenderer: pdf, readerWorkCoordinator: reader, applicationScope: scope)
  }

  private func checkFile(_ url: URL) throws {
    let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
    #expect(values.isRegularFile == true)
    #expect((values.fileSize ?? 0) > 0)
  }

  @Test func downloadCompletionBackfillsKavitaCoverCacheFromDownloadedComicArchive() async throws {
    let item = downloaded("1", "Downloaded Comic", .CBZ)
    try await dir.archive(document(item), [("001.jpg", try downloadedCoverBytes())])
    let effect = DownloadedRemoteCoverCacheBackfillSideEffect(backfiller: backfiller(item))
    try await effect.onDownloadCompleted(item: item)
    try checkFile(cached(item))
  }

  @Test func downloadCompletionBackfillsKavitaCoverCacheFromDownloadedPdfFirstPage() async throws {
    let item = downloaded("pdf", "Downloaded PDF", .PDF)
    try Data("placeholder pdf".utf8).write(to: document(item))
    let renderer = FakeDownloadedPdfCoverRenderer(try downloadedCoverBytes())
    let effect = DownloadedRemoteCoverCacheBackfillSideEffect(backfiller: backfiller(item, pdf: renderer))
    #expect(effect.supports(item: item))
    try await effect.onDownloadCompleted(item: item)
    try checkFile(cached(item))
    #expect(renderer.requestedUris.withLock { $0.contains(document(item)) })
  }

  @Test func downloadCompletionDefersDownloadedCoverBackfillWhileReaderSessionIsActive() async throws {
    let item = downloaded("active", "Reader Active Comic", .CBZ)
    try await dir.archive(document(item), [("001.jpg", try downloadedCoverBytes())])
    let lease = reader.beginReaderSession(itemId: item.id)
    defer { lease.close() }
    let filler = backfiller(item)
    let effect = DownloadedRemoteCoverCacheBackfillSideEffect(backfiller: filler)
    let completed = CurrentValueFlow(false)
    let task = scope.launch {
      try await effect.onDownloadCompleted(item: item)
      completed.set(true)
    }
    let deadline = ContinuousClock.now + .seconds(5)
    while !completed.value && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(1)) }
    try #require(completed.value)
    try await task.value
    #expect(!FileManager.default.fileExists(atPath: cached(item).path))
    let deferred = try #require(filler.scheduledBackfillJobFor(itemId: item.id))
    lease.close()
    try await deferred.value
    try checkFile(cached(item))
  }

  @Test func addedCbzFirstNaturalImageAndCbrFallbackToZip() async throws {
    let bytes = try downloadedCoverBytes()
    for format in [FormatType.CBZ, .CBR] {
      let item = downloaded(format.rawValue, "A Comic", format)
      try await dir.archive(document(item), [("10.jpg", Data([1])), ("2.jpg", bytes), ("ComicInfo.xml", Data())])
      let filler = backfiller(item)
      #expect(filler.hasStoredDocument(item: item))
      #expect(try await filler.backfillOriginalCoverFromStoredDocument(item: item))
      #expect(try Data(contentsOf: cached(item)) == bytes)
    }
  }

  @Test func addedEpubExtractsManifestCover() async throws {
    let item = downloaded("epub", "A Book", .EPUB)
    let bytes = try downloadedCoverBytes()
    let container = #"<container><rootfiles><rootfile full-path="OPS/book.opf"/></rootfiles></container>"#
    let package = #"<package><manifest><item properties="cover-image" href="art/cover.jpg"/></manifest></package>"#
    try await dir.archive(document(item), [("META-INF/container.xml", Data(container.utf8)),
      ("OPS/book.opf", Data(package.utf8)), ("OPS/art/cover.jpg", bytes)])
    #expect(try await backfiller(item).backfillOriginalCoverFromStoredDocument(item: item))
    #expect(try Data(contentsOf: cached(item)) == bytes)
  }

  @Test func addedPdfRendersFirstPageOnWhiteAt1200PixelsAsPng() async throws {
    let item = downloaded("pdf", "A PDF", .PDF)
    var box = CGRect(x: 0, y: 0, width: 200, height: 300)
    let pdf = try #require(CGContext(document(item) as CFURL, mediaBox: &box, nil))
    pdf.beginPDFPage(nil)
    pdf.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
    pdf.fill(CGRect(x: 50, y: 75, width: 100, height: 150))
    pdf.endPDFPage()
    pdf.beginPDFPage(nil)
    pdf.fill(box)
    pdf.endPDFPage()
    pdf.closePDF()
    let filler = backfiller(item, pdf: CoreGraphicsDownloadedPdfCoverRenderer())
    #expect(try await filler.backfillOriginalCoverFromStoredDocument(item: item))
    let bytes = try Data(contentsOf: cached(item))
    #expect(bytes.starts(with: [137, 80, 78, 71, 13, 10, 26, 10]))
    let source = try #require(CGImageSourceCreateWithData(bytes as CFData, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    #expect(image.width == 800)
    #expect(image.height == 1200)
    let sample = try #require(CGContext(data: nil, width: 800, height: 1200, bitsPerComponent: 8, bytesPerRow: 3200,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    sample.draw(image, in: CGRect(x: 0, y: 0, width: 800, height: 1200))
    defer { withExtendedLifetime(sample) {} }
    let pixels = try #require(sample.data).assumingMemoryBound(to: UInt8.self)
    #expect(Array(UnsafeBufferPointer(start: pixels, count: 4)) == [255, 255, 255, 255])
    #expect(Array(UnsafeBufferPointer(start: pixels.advanced(by: 600 * 3200 + 400 * 4), count: 4)) == [0, 0, 0, 255])
  }

  @Test func finding6InvalidPdfThrowsThroughBackfillAndCompletion() async throws {
    let item = downloaded("invalid", "Truncated PDF", .PDF)
    try Data("%PDF-1.4\n1 0 obj\n<< /Type /Catalog".utf8).write(to: document(item))
    let filler = backfiller(item, pdf: CoreGraphicsDownloadedPdfCoverRenderer())
    let effect = DownloadedRemoteCoverCacheBackfillSideEffect(backfiller: filler)
    await #expect(throws: CocoaError(.fileReadCorruptFile)) {
      try await filler.backfillOriginalCoverFromStoredDocument(item: item)
    }
    await #expect(throws: CocoaError(.fileReadCorruptFile)) {
      try await effect.onDownloadCompleted(item: item)
    }
    let lease = reader.beginReaderSession(itemId: item.id)
    defer { lease.close() }
    try await effect.onDownloadCompleted(item: item)
    let deferred = try #require(filler.scheduledBackfillJobFor(itemId: item.id))
    lease.close()
    await #expect(throws: CocoaError(.fileReadCorruptFile)) { try await deferred.value }
    #expect(filler.scheduledBackfillJobFor(itemId: item.id) == nil)
    #expect(!FileManager.default.fileExists(atPath: cached(item).path))
  }

  @Test func addedCachedOriginalAndLegacyNamesSkipRendering() async throws {
    let renderer = FakeDownloadedPdfCoverRenderer()
    for legacy in [true, false] {
      let item = downloaded(legacy ? "old" : "current", "Cached PDF", .PDF)
      let folder = cached(item).deletingLastPathComponent()
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      let file = legacy ? folder.appendingPathComponent("legacy.cover") : cached(item)
      let bytes = try downloadedCoverBytes()
      try bytes.write(to: file)
      let filler = backfiller(item, pdf: renderer, legacy: legacy ? ["legacy.cover"] : [])
      #expect(try await filler.backfillOriginalCoverFromStoredDocument(item: item))
      #expect(try Data(contentsOf: file) == bytes)
      #expect(FileManager.default.fileExists(atPath: cached(item).path) == !legacy)
    }
    #expect(renderer.requestedUris.withLock { $0.isEmpty })
  }

  @Test func addedLocalAndUnsupportedSource() async throws {
    let original = downloaded("1", "Downloaded Comic", .CBZ)
    let filler = backfiller(original)
    for source in [SourceType.LOCAL, .GRIMMORY] {
      let item = original.copy { $0.sourceType = source }
      #expect(!filler.supportsDownloadCompletion(item: item))
      #expect(!filler.hasStoredDocument(item: item))
      #expect(try await !filler.backfillOriginalCoverFromStoredDocument(item: item))
    }
  }

  @Test func noCoverAccessWithStoredDownloadSkipsRenderer() async throws {
    let item = coverItem("grimmory:item:1", source: .GRIMMORY).copy { $0.format = .PDF }
    let renderer = FakeDownloadedPdfCoverRenderer(try downloadedCoverBytes())
    let filler = backfiller(item, pdf: renderer)
    #expect(filler.hasStoredDocument(item: item))
    #expect(filler.supportsDownloadCompletion(item: item))
    #expect(try await !filler.backfillOriginalCoverFromStoredDocument(item: item))
    #expect(renderer.requestedUris.withLock { $0.isEmpty })
  }

  @Test func addedActiveReaderSharesOneJobPerItem() async throws {
    let item = downloaded("pdf", "A PDF", .PDF)
    let renderer = FakeDownloadedPdfCoverRenderer(try downloadedCoverBytes())
    let filler = backfiller(item, pdf: renderer)
    let lease = reader.beginReaderSession(itemId: item.id)
    defer { lease.close() }
    let first = filler.scheduleBackfillOriginalCoverFromStoredDocument(item: item)
    let second = filler.scheduleBackfillOriginalCoverFromStoredDocument(item: item)
    #expect(first == second)
    #expect(renderer.requestedUris.withLock { $0.isEmpty })
    lease.close()
    try await first.value
    #expect(renderer.requestedUris.withLock { $0.count } == 1)
    #expect(filler.scheduledBackfillJobFor(itemId: item.id) == nil)
  }
}
