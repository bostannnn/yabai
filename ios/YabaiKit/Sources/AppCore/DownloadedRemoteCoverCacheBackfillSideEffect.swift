import CoreCommon
import CoreGraphics
import CoreModel
import DataLocal
import FeatureDownloads
import FeatureLibraryCovers
import FeatureReaderComics
import FeatureReaderCore
import Foundation
import ImageIO
import PDFKit
import Synchronization
import UniformTypeIdentifiers

public protocol DownloadedRemoteCoverBackfiller: Sendable {
  func hasStoredDocument(item: ReadableItem) -> Bool
  @discardableResult
  func backfillOriginalCoverFromStoredDocument(item: ReadableItem) async throws -> Bool
}

private let backfillableCoverFormats: Set<FormatType> = [.CBZ, .CBR, .EPUB, .PDF]

public final class DownloadedRemoteCoverCacheBackfiller: DownloadedRemoteCoverBackfiller {
  private let remoteDownloadDataSources: [any RemoteItemDownloadDataSource]
  private let coverStore: PersistentRemoteCoverStore
  private let coverAccess: [SourceType: any SourceCoverAccess]
  private let pdfCoverRenderer: any DownloadedPdfCoverRenderer
  private let readerWorkCoordinator: ReaderWorkCoordinator
  private let applicationScope: TaskScope
  private let comicArchiveCodecs: [any ComicArchiveCodec]

  private struct Job {
    let id: UUID
    let task: Task<Void, any Error>
  }
  private let jobs = Mutex<[[UInt16]: Job]>([:])

  public init(
    cacheDirectory: URL, remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    coverStore: PersistentRemoteCoverStore, coverAccess: [SourceType: any SourceCoverAccess],
    pdfCoverRenderer: any DownloadedPdfCoverRenderer,
    readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator(),
    applicationScope: TaskScope
  ) {
    self.remoteDownloadDataSources = remoteDownloadDataSources
    self.coverStore = coverStore
    self.coverAccess = coverAccess
    self.pdfCoverRenderer = pdfCoverRenderer
    self.readerWorkCoordinator = readerWorkCoordinator
    self.applicationScope = applicationScope
    comicArchiveCodecs = defaultComicArchiveCodecs(cacheDirectory: cacheDirectory)
  }

  public func hasStoredDocument(item: ReadableItem) -> Bool {
    item.sourceType != .LOCAL && backfillableCoverFormats.contains(item.format)
      && remoteDownloadDataSources.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item) != nil
  }

  public func supportsDownloadCompletion(item: ReadableItem) -> Bool {
    item.sourceType != .LOCAL && backfillableCoverFormats.contains(item.format)
      && remoteDownloadDataSources.downloadDataSourceFor(item: item) != nil
  }

  public func shouldDeferBackfillForReader() -> Bool { readerWorkCoordinator.isReaderOpeningOrActive }

  @discardableResult
  public func scheduleBackfillOriginalCoverFromStoredDocument(item: ReadableItem) -> Task<Void, any Error> {
    let key = textKey(item.id)
    return jobs.withLock { pending in
      if let job = pending[key], !job.task.isCancelled { return job.task }
      let id = UUID()
      let task = applicationScope.launch { [self] in
        defer {
          jobs.withLock { if $0[key]?.id == id { $0[key] = nil } }
        }
        try Task.checkCancellation()
        try await backfillOriginalCoverFromStoredDocument(item: item)
      }
      pending[key] = Job(id: id, task: task)
      return task
    }
  }

  func scheduledBackfillJobFor(itemId: String) -> Task<Void, any Error>? {
    jobs.withLock { $0[textKey(itemId)]?.task }
  }

  @discardableResult
  @concurrent public func backfillOriginalCoverFromStoredDocument(item: ReadableItem) async throws -> Bool {
    guard let uri = remoteDownloadDataSources.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item),
      let target = coverAccess[item.sourceType]?.backfillTarget(item: item)
    else { return false }
    if hasCachedCover(target) { return true }
    try await readerWorkCoordinator.awaitBackgroundWorkAllowed()
    if hasCachedCover(target) { return true }
    guard let bytes = try await coverBytesFor(item: item, uri: uri), !bytes.isEmpty else { return false }
    try await readerWorkCoordinator.awaitBackgroundWorkAllowed()
    let directory = target.storage.storageDirectoryName
    return try await coverStore.withStorageLock(storageDirectoryName: directory) { [self] in
      if hasCachedCover(target) { return true }
      let destination = coverStore.persistentCoverFile(
        storageDirectoryName: directory, fileName: target.baseFileName)
      try await writeFileAtomically(
        destination: destination, targetDescription: "downloaded cover for \(item.title)"
      ) { try bytes.write(to: $0) }
      coverStore.recordPersistentCoverFile(
        storageDirectoryName: directory, fileName: target.baseFileName, file: destination)
      return true
    }
  }

  private func hasCachedCover(_ target: DownloadedRemoteCoverBackfillTarget) -> Bool {
    ([target.baseFileName] + target.legacyBaseFileNames).contains { name in
      coverStore.cachedCoverFile(
        storageDirectoryName: target.storage.storageDirectoryName, fileName: name,
        legacyDirectoryName: target.storage.legacyDirectoryName) != nil
    }
  }

  private func coverBytesFor(item: ReadableItem, uri: URL) async throws -> Data? {
    try await readerWorkCoordinator.awaitBackgroundWorkAllowed()
    switch item.format {
    case .CBZ, .CBR: return try await comicCoverBytesFor(item: item, uri: uri)
    case .EPUB: return try await epubCoverBytesFor(uri: uri)
    case .PDF: return try await pdfCoverRenderer.coverBytes(uri: uri)
    }
  }

  private func comicCoverBytesFor(item: ReadableItem, uri: URL) async throws -> Data? {
    let codecs = comicArchiveCodecs.filter { $0.format == item.format }
      + comicArchiveCodecs.filter { $0.format != item.format }
    for codec in codecs {
      try await readerWorkCoordinator.awaitBackgroundWorkAllowed()
      guard let name = try await codec.listImageEntries(archiveURL: uri).first else { continue }
      try await readerWorkCoordinator.awaitBackgroundWorkAllowed()
      if let data = try await codec.readEntryBytes(archiveURL: uri, entryName: name) { return data }
    }
    return nil
  }

  private func epubCoverBytesFor(uri: URL) async throws -> Data? {
    try await readerWorkCoordinator.awaitBackgroundWorkAllowed()
    guard let name = try await extractEpubMetadata(url: uri)?.coverEntryName else { return nil }
    try await readerWorkCoordinator.awaitBackgroundWorkAllowed()
    return try await readZipEntryBytes(url: uri, entryName: name)
  }
}

public protocol DownloadedPdfCoverRenderer: Sendable {
  func coverBytes(uri: URL) async throws -> Data?
}

public struct CoreGraphicsDownloadedPdfCoverRenderer: DownloadedPdfCoverRenderer {
  private static let longEdge: Float = 1200
  public init() {}

  @concurrent public func coverBytes(uri: URL) async throws -> Data? {
    try Task.checkCancellation()
    guard let document = PDFDocument(url: uri) else { throw CocoaError(.fileReadCorruptFile) }
    return try coverBytes(document: document)
  }

  func coverBytes(document: PDFDocument) throws -> Data? {
    guard !document.isLocked else { throw CocoaError(.fileReadNoPermission) }
    guard document.pageCount > 0 else { return nil }
    guard let page = document.page(at: 0)?.pageRef else { throw CocoaError(.fileReadCorruptFile) }
    let box = page.getBoxRect(.cropBox).intersection(page.getBoxRect(.mediaBox))
    let rotated = page.rotationAngle % 180 != 0
    let pageWidth = rotated ? box.height : box.width
    let pageHeight = rotated ? box.width : box.height
    let w = Float(pageWidth).rounded(.towardZero)
    let h = Float(pageHeight).rounded(.towardZero)
    guard w.isFinite, h.isFinite, w > 0, h > 0 else { return nil }
    let scale = Self.longEdge / max(w, h)
    let width = max(1, Int(w * scale))
    let height = max(1, Int(h * scale))
    guard let context = CGContext(
      data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    let bounds = CGRect(x: 0, y: 0, width: width, height: height)
    context.setFillColor(gray: 1, alpha: 1)
    context.fill(bounds)
    // The page transform only scales down. Scale the rotated crop to fill the truncated raster.
    context.scaleBy(x: CGFloat(width) / pageWidth, y: CGFloat(height) / pageHeight)
    let natural = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
    context.concatenate(page.getDrawingTransform(.cropBox, rect: natural, rotate: 0, preserveAspectRatio: true))
    context.drawPDFPage(page)
    try Task.checkCancellation()
    let bytes = NSMutableData()
    guard let image = context.makeImage(),
      let output = CGImageDestinationCreateWithData(bytes, UTType.png.identifier as CFString, 1, nil)
    else { return nil }
    CGImageDestinationAddImage(output, image, nil)
    guard CGImageDestinationFinalize(output), bytes.length > 0 else { return nil }
    return bytes as Data
  }
}

public struct DownloadedRemoteCoverCacheBackfillSideEffect: DownloadCompletionSideEffect {
  private let backfiller: DownloadedRemoteCoverCacheBackfiller
  public init(backfiller: DownloadedRemoteCoverCacheBackfiller) { self.backfiller = backfiller }

  public func supports(item: ReadableItem) -> Bool { backfiller.supportsDownloadCompletion(item: item) }

  public func onDownloadCompleted(item: ReadableItem) async throws {
    if backfiller.shouldDeferBackfillForReader() {
      backfiller.scheduleBackfillOriginalCoverFromStoredDocument(item: item)
      return
    }
    try await backfiller.backfillOriginalCoverFromStoredDocument(item: item)
  }
}
