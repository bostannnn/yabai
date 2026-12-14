import CoreModel
import FeatureDownloads
import FeatureReaderComics
import Foundation
import Synchronization

private struct ResolvedComicArchive: Hashable, Sendable {
  let format: FormatType
  let allEntries: [String]
  let imageEntries: [String]

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.format == rhs.format && lhs.allEntries.elementsEqual(rhs.allEntries, by: textEquals)
      && lhs.imageEntries.elementsEqual(rhs.imageEntries, by: textEquals)
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(format)
    hasher.combine(allEntries.map(textKey))
    hasher.combine(imageEntries.map(textKey))
  }
}

private struct DownloadedComicArchiveDiagnostic: Hashable, Sendable {
  let fileBytes: Int64?
  let firstBytesHex: String?
  let allEntryCount: Int
  let imageEntryCount: Int
  let firstEntryNames: [String]

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.fileBytes == rhs.fileBytes && lhs.firstBytesHex.map(textKey) == rhs.firstBytesHex.map(textKey)
      && lhs.allEntryCount == rhs.allEntryCount && lhs.imageEntryCount == rhs.imageEntryCount
      && lhs.firstEntryNames.elementsEqual(rhs.firstEntryNames, by: textEquals)
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(fileBytes)
    hasher.combine(firstBytesHex.map(textKey))
    hasher.combine(allEntryCount)
    hasher.combine(imageEntryCount)
    hasher.combine(firstEntryNames.map(textKey))
  }
}

final class DownloadedComicRecords: ArchiveComicRecordProvider {
  private let sources: [any RemoteItemDownloadDataSource]
  private let entries: DownloadedRemoteComicArchiveEntryCache
  private let loader: DownloadedRemoteComicEntryCacheCoordinator
  private let codecs: [any ComicArchiveCodec]
  private let formats = Mutex<[[UInt16]: FormatType]>([:])
  private let diagnostics = Mutex<[[UInt16]: DownloadedComicArchiveDiagnostic]>([:])

  init(
    sources: [any RemoteItemDownloadDataSource], entries: DownloadedRemoteComicArchiveEntryCache,
    codecs: [any ComicArchiveCodec]
  ) {
    self.sources = sources
    self.entries = entries
    self.codecs = codecs
    loader = .init(archiveEntryCache: entries)
  }

  private func storedDocumentUriFor(_ item: ReadableItem) -> URL? {
    sources.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item)
  }

  func hasStoredDocument(_ item: ReadableItem) -> Bool {
    storedDocumentUriFor(item) != nil && item.format.isComicReaderFormat()
  }

  func invalidate(_ id: String) {
    loader.invalidate(itemId: id)
    diagnostics.withLock { $0[textKey(id)] = nil }
    formats.withLock { $0[textKey(id)] = nil }
  }

  func getPages(item: ReadableItem) -> [ComicPageSpec] {
    guard hasStoredDocument(item) else { return [] }
    if let names = entries.get(itemId: item.id), !names.isEmpty { return names.pageSpecs(item) }
    return (0..<max(0, item.pageCount ?? 0)).map {
      ComicPageSpec(
        id: String($0), pageIndex: $0, contentDescription: "\(item.libraryDisplayLabel()) page \($0 + 1)")
    }
  }

  func resolvedArchivePagesFor(_ item: ReadableItem) async throws -> [ComicPageSpec]? {
    try await archiveEntryNamesFor(item)?.pageSpecs(item)
  }

  func recordFor(item: ReadableItem) async throws -> LocalDocumentRecord? {
    guard let names = try await archiveEntryNamesFor(item) else { return nil }
    return localRecordForCachedEntries(item, names)
  }

  func knownRecordFor(item: ReadableItem) -> LocalDocumentRecord? {
    guard hasStoredDocument(item) else { return nil }
    return localRecordForCachedEntries(item, entries.get(itemId: item.id) ?? [])
  }

  func entryNameFor(record: LocalDocumentRecord, page: ComicPageSpec) -> String? {
    guard record.pageEntryNames.indices.contains(page.pageIndex) else { return nil }
    return record.pageEntryNames[page.pageIndex]
  }

  private func localRecordForCachedEntries(_ item: ReadableItem, _ names: [String]) -> LocalDocumentRecord? {
    guard let url = storedDocumentUriFor(item), !names.isEmpty else { return nil }
    return LocalDocumentRecord(
      id: item.id, uri: url.absoluteString, displayName: item.title, title: item.title,
      format: formats.withLock { $0[textKey(item.id)] } ?? item.format,
      pageCount: names.count, pageEntryNames: names, coverUri: item.coverUrl,
      author: item.bookMetadata?.author, series: item.comicMetadata?.series,
      issueTitle: item.comicMetadata?.issueTitle, volume: item.comicMetadata?.volume,
      issueNumber: item.comicMetadata?.issueNumber,
      addedAtEpochMillis: item.addedAtEpochMillis ?? currentEpochMillis())
  }

  func archiveEntryNamesFor(_ item: ReadableItem) async throws -> [String]? {
    guard let url = storedDocumentUriFor(item) else { return nil }
    return try await loader.entryNamesFor(itemId: item.id) { [self] in
      guard let archive = try await resolveArchiveCodecAndEntries(item, url) else { return [] }
      formats.withLock { $0[textKey(item.id)] = archive.format }
      return archive.imageEntries
    }
  }

  private func prioritizedCodecs(_ item: ReadableItem) -> [any ComicArchiveCodec] {
    let preferred = formats.withLock { $0[textKey(item.id)] } ?? item.format
    var result = codecs
    if let index = result.firstIndex(where: { $0.format == preferred }) {
      let codec = result.remove(at: index)
      result.insert(codec, at: 0)
    }
    return result
  }

  private func resolveArchiveCodecAndEntries(_ item: ReadableItem, _ url: URL) async throws
    -> ResolvedComicArchive?
  {
    var first: ResolvedComicArchive?
    for codec in prioritizedCodecs(item) {
      let all = try await codec.listEntries(archiveURL: url)
      let images = all.filter { $0.isImageEntryName() }.sorted(by: NaturalPageOrderComparator)
      let archive = ResolvedComicArchive(format: codec.format, allEntries: all, imageEntries: images)
      if first == nil { first = archive }
      if !images.isEmpty { return archive }
    }
    return first
  }

  @concurrent func inspectArchiveForDiagnostics(_ item: ReadableItem) async throws {
    guard let url = storedDocumentUriFor(item) else { return }
    try Task.checkCancellation()
    let prefix = try await runSuspendCatching {
      let handle = try FileHandle(forReadingFrom: url)
      defer { try? handle.close() }
      return try handle.read(upToCount: 12) ?? Data()
    }
    guard let archive = try await resolveArchiveCodecAndEntries(item, url) else { return }
    try Task.checkCancellation()
    formats.withLock { $0[textKey(item.id)] = archive.format }
    let attributes = url.isFileURL ? try? FileManager.default.attributesOfItem(atPath: url.path) : nil
    let size =
      attributes?[.type] as? FileAttributeType == .typeRegular
      ? (attributes?[.size] as? NSNumber)?.int64Value : nil
    let diagnostic = DownloadedComicArchiveDiagnostic(
      fileBytes: size,
      firstBytesHex: (try? prefix.get())?.map { String(format: "%02x", $0) }.joined(separator: " "),
      allEntryCount: archive.allEntries.count, imageEntryCount: archive.imageEntries.count,
      firstEntryNames: Array(archive.allEntries.prefix(5)))
    diagnostics.withLock { $0[textKey(item.id)] = diagnostic }
  }

  func diagnostic(_ item: ReadableItem) -> ComicPagesUnavailableDiagnostic {
    let unsupported = !item.format.isComicReaderFormat()
    let source = sources.downloadDataSourceFor(item: item)
    let url = source?.storedDocumentUri(item: item)
    let names = entries.get(itemId: item.id)
    let archive = diagnostics.withLock { $0[textKey(item.id)] }
    let title: String
    let kind: ComicPagesUnavailableKind
    if unsupported {
      (title, kind) = ("Unsupported downloaded comic format", .Unsupported)
    } else if source == nil {
      (title, kind) = ("No download data source for this comic", .NotConnected)
    } else if url == nil {
      (title, kind) = ("Downloaded comic file was not found", .FileGone)
    } else if archive?.allEntryCount == 0 {
      (title, kind) = ("Downloaded comic archive has no entries", .NoPages)
    } else if names?.isEmpty == true {
      (title, kind) = ("Downloaded comic archive has no readable pages", .NoPages)
    } else if item.pageCount == nil {
      (title, kind) = ("Downloaded comic pages are still being inspected", .Loading)
    } else {
      (title, kind) = ("Downloaded comic pages are not ready", .Loading)
    }
    var detail = "itemId=\(item.id), source=\(item.sourceType.rawValue), format=\(item.format.rawValue)"
    detail += ", remoteId=\(item.remoteId ?? ""), remoteFileId=\(item.remoteFileId ?? "")"
    detail += ", pageCount=\(item.pageCount.map(String.init) ?? "unknown")"
    detail += ", storedUri=\(url?.absoluteString ?? "")"
    detail += ", cachedEntries=\(names.map { String($0.count) } ?? "not loaded")"
    if let archive {
      detail += ", fileBytes=\(archive.fileBytes.map(String.init) ?? "unknown")"
      detail += ", firstBytes=\(archive.firstBytesHex ?? "")"
      detail += ", archiveEntries=\(archive.allEntryCount), imageEntries=\(archive.imageEntryCount)"
      if !archive.firstEntryNames.isEmpty {
        detail += ", firstEntries=\(archive.firstEntryNames.joined(separator: " / "))"
      }
    }
    if unsupported { detail += ", reason=Downloaded comic reader supports CBZ/CBR only." }
    return .init(title: title, detail: detail, kind: kind)
  }
}

extension Array where Element == String {
  fileprivate func pageSpecs(_ item: ReadableItem) -> [ComicPageSpec] {
    enumerated().map { index, name in
      ComicPageSpec(
        id: name, pageIndex: index, contentDescription: "\(item.libraryDisplayLabel()) page \(index + 1)")
    }
  }
}
