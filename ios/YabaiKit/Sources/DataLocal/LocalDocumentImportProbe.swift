import CoreModel
import FeatureReaderComics
import Foundation
import os

let localImportLogger = Logger(subsystem: "com.example.unifiedreader", category: "ImportedComicArchive")
struct LocalDocumentImportProbe: Sendable {
  let comicArchiveCodecs: [any ComicArchiveCodec]

  @concurrent func probe(url: URL, displayName: String, contentType: String?,
    relativeName: String, persistedUri: String) async throws -> LocalDocumentRecord? {
    try Task.checkCancellation()
    return try await resolveImportedRecord(displayName: displayName, contentType: contentType,
      url: url, relativeName: relativeName, persistedUri: persistedUri)
  }
  private func resolveImportedRecord(displayName: String, contentType: String?, url: URL,
    relativeName: String, persistedUri: String) async throws -> LocalDocumentRecord? {
    if isEpubDocument(displayName, contentType), try await isValidEpubDocument(url) {
      let metadata = try await extractEpubMetadata(url: url)
      return LocalDocumentRecord(id: buildItemId(relativeName, .EPUB), uri: persistedUri,
        displayName: displayName, title: nonblank(metadata?.title) ?? displayName.removeSuffixIgnoreCase(".epub"),
        format: .EPUB, pageCount: 0, pageEntryNames: [], author: metadata?.author,
        epubCoverEntryName: metadata?.coverEntryName, summary: metadata?.description)
    }
    if isPdfDocument(displayName, contentType), try isValidPdfDocument(url) {
      return LocalDocumentRecord(id: buildItemId(relativeName, .PDF), uri: persistedUri,
        displayName: displayName, title: displayName.removeSuffixIgnoreCase(".pdf"),
        format: .PDF, pageCount: 0, pageEntryNames: [])
    }
    guard let archive = try await resolveComicArchive(displayName: displayName, url: url),
      !archive.pageEntryNames.isEmpty else { return nil }
    return LocalDocumentRecord(id: buildItemId(relativeName, archive.codec.format), uri: persistedUri,
      displayName: displayName, title: displayName.comicArchiveTitle(), format: archive.codec.format,
      pageCount: archive.pageEntryNames.count, pageEntryNames: archive.pageEntryNames,
      author: archive.comicMetadata?.writer, series: archive.comicMetadata?.series,
      issueTitle: archive.comicMetadata?.issueTitle, volume: archive.comicMetadata?.volume,
      issueNumber: archive.comicMetadata?.issueNumber, summary: archive.comicMetadata?.summary)
  }
  private struct ResolvedComicArchive {
    let codec: any ComicArchiveCodec
    let pageEntryNames: [String]
    let comicMetadata: ImportedComicMetadata?
  }
  private func resolveComicArchive(displayName: String, url: URL) async throws -> ResolvedComicArchive? {
    let codecs = comicArchiveCodecs.sorted {
      $0.matchesFileName(fileName: displayName) && !$1.matchesFileName(fileName: displayName)
    }
    for codec in codecs {
      do {
        try Task.checkCancellation()
        let entries = try await codec.listEntries(archiveURL: url)
        let pages = entries.filter { $0.isImageEntryName() }.sorted(by: NaturalPageOrderComparator)
        if pages.isEmpty { continue }
        var metadata: ImportedComicMetadata?
        if let entry = entries.first(where: isComicInfoEntryName),
          let bytes = try await codec.readEntryBytes(archiveURL: url, entryName: entry) {
          metadata = parseComicInfoMetadata(bytes)
        }
        try Task.checkCancellation()
        return ResolvedComicArchive(codec: codec, pageEntryNames: pages, comicMetadata: metadata)
      } catch {
        try Task.checkCancellation()
        if error is CancellationError { throw error }
        localImportLogger.warning("Failed to probe \(codec.format.rawValue, privacy: .public) archive for \(displayName, privacy: .public): \(String(describing: error), privacy: .public)")
      }
    }
    try Task.checkCancellation()
    return nil
  }
  private func isValidEpubDocument(_ url: URL) async throws -> Bool {
    do {
      let codec = ZipComicArchiveCodec()
      let names = try await codec.listEntries(archiveURL: url)
      let bytes = try await codec.readEntryBytes(archiveURL: url, entryName: "mimetype")
      try Task.checkCancellation()
      return bytes.map { textEquals(trimmed(String(decoding: $0, as: UTF8.self)), IMPORTED_EPUB_MIMETYPE) } == true
        && names.contains { textEquals($0, "META-INF/container.xml") }
        && names.contains { $0.endsWithIgnoreCase(".opf") }
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      localImportLogger.warning("Failed to validate EPUB import for \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
      return false
    }
  }
  private func isValidPdfDocument(_ url: URL) throws -> Bool {
    do {
      try Task.checkCancellation()
      let input = try FileHandle(forReadingFrom: url)
      defer { try? input.close() }
      return try input.read(upToCount: PDF_SIGNATURE.count) == PDF_SIGNATURE
    } catch {
      try Task.checkCancellation()
      if error is CancellationError { throw error }
      localImportLogger.warning("Failed to validate PDF import for \(url.absoluteString, privacy: .public): \(String(describing: error), privacy: .public)")
      return false
    }
  }
}
func buildItemId(_ relativeName: String, _ format: FormatType) -> String {
  format.localImportFormatSpec().idPrefix + "-" + String(UInt32(bitPattern: kotlinStringHashCode(relativeName)), radix: 16)
}
