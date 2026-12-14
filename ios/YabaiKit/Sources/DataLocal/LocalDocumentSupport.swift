import CoreDatabase
import CoreModel
import FeatureReaderComics
import Foundation

public protocol LocalDocumentDataSource: Sendable {
  var isHydratedFlow: CurrentValueFlow<Bool> { get }
  var importedItemsFlow: CurrentValueFlow<[ReadableItem]> { get }
  func getImportedItems() -> [ReadableItem]
  func `import`(url: URL) async throws -> ReadableItem?
  func removeById(itemId: String) async throws -> Bool
  func removeById(itemId: String, onCommitted: @Sendable () -> Void) async throws -> Bool
  func getPageCount(item: ReadableItem) -> Int
  func getDocumentUri(item: ReadableItem) -> URL?
}
extension LocalDocumentDataSource {
  public func removeById(itemId: String, onCommitted: @Sendable () -> Void) async throws -> Bool {
    guard try await removeById(itemId: itemId) else { return false }
    onCommitted()
    return true
  }
}
public protocol LocalDocumentHydrator: Sendable {
  func hydrate() async throws
}
let LOCAL_LIBRARY_ID = "local-imports"
let IMPORTED_EPUB_MIMETYPE = "application/epub+zip"
let IMPORTED_PDF_MIMETYPE = "application/pdf"
let PDF_SIGNATURE = Data("%PDF-".utf8)

extension LocalDocumentRecord {
  func toEntity(documentUri storedUri: String? = nil) throws -> ImportedComicArchiveEntity {
    // Only app-owned file URLs become relative names. Preserve legacy non-file URIs verbatim.
    let documentUri = storedUri ?? URL(string: uri).flatMap { $0.isFileURL ? $0.lastPathComponent : nil } ?? uri
    let json = String(decoding: try JSONEncoder().encode(pageEntryNames), as: UTF8.self)
    return ImportedComicArchiveEntity(itemId: id, documentUri: documentUri, displayName: displayName,
      title: title, coverFileName: coverFileName, format: format.rawValue, pageCount: pageCount,
      pageEntryNamesJson: json, author: author, series: series, issueTitle: issueTitle,
      volume: volume, issueNumber: issueNumber, updatedAtEpochMillis: addedAtEpochMillis, summary: summary)
  }
  func comicWriters() -> [String] {
    guard format == .CBZ || format == .CBR else { return [] }
    return (author ?? "").components(separatedBy: ",").map(trimmed).filter { !$0.isEmpty }
  }
  func isSupportedLocalFormat() -> Bool {
    switch format { case .CBZ, .CBR, .EPUB, .PDF: true }
  }
}
func recordToReadableItem(_ record: LocalDocumentRecord) -> ReadableItem {
  let spec = record.format.localImportFormatSpec()
  let writers = record.comicWriters()
  let comic = record.series != nil || record.issueTitle != nil || record.volume != nil
    || record.issueNumber != nil || !writers.isEmpty
  return ReadableItem(id: record.id, sourceType: spec.sourceType, libraryId: spec.libraryId,
    isLocalImport: true, title: record.title, format: record.format,
    pageCount: record.pageCount > 0 ? record.pageCount : nil, coverUrl: record.coverUri,
    description: nonblank(record.summary), addedAtEpochMillis: record.addedAtEpochMillis,
    bookMetadata: record.format == .CBZ || record.format == .CBR ? nil : record.author.map { BookMetadata(author: $0) },
    comicMetadata: comic ? ComicMetadata(series: record.series, issueTitle: record.issueTitle,
      volume: record.volume, issueNumber: record.issueNumber, writers: writers) : nil)
}
func entityToRecord(_ entity: ImportedComicArchiveEntity, coverUri: String? = nil,
  documentUriResolver: (String) -> String = { $0 }) throws -> LocalDocumentRecord {
  let format = entity.format.toFormatTypeOrNull() ?? .CBZ
  let json = try JSONSerialization.jsonObject(with: Data(entity.pageEntryNamesJson.utf8))
  guard let array = json as? [Any] else { throw LocalDocumentMappingError.invalidPageEntryList }
  // JSONArray.optString stringifies non-string values (including JSON null).
  let names = try array.map { value -> String in
    if let string = value as? String { return string }
    return String(decoding: try JSONSerialization.data(withJSONObject: value,
      options: [.fragmentsAllowed, .sortedKeys]), as: UTF8.self)
  }.filter { !$0.isEmpty }
  return LocalDocumentRecord(id: entity.itemId, uri: documentUriResolver(entity.documentUri),
    displayName: entity.displayName, title: nonblank(entity.title) ?? format.localImportTitleFallback(entity.displayName),
    format: format, pageCount: entity.pageCount, pageEntryNames: names,
    coverFileName: entity.coverFileName, coverUri: coverUri, author: entity.author,
    series: entity.series, issueTitle: entity.issueTitle, volume: entity.volume,
    issueNumber: entity.issueNumber, addedAtEpochMillis: entity.updatedAtEpochMillis, summary: entity.summary)
}
enum LocalDocumentMappingError: Error { case invalidPageEntryList }
struct LocalImportFormatSpec: Hashable, Sendable {
  let idPrefix: String
  let libraryId: String
  let sourceType: SourceType
}
private let comicLocalImportFormatSpec = LocalImportFormatSpec(idPrefix: "comic", libraryId: LOCAL_LIBRARY_ID, sourceType: .LOCAL)
private let epubLocalImportFormatSpec = LocalImportFormatSpec(idPrefix: "document", libraryId: LOCAL_LIBRARY_ID, sourceType: .LOCAL)
private let pdfLocalImportFormatSpec = LocalImportFormatSpec(idPrefix: "document", libraryId: LOCAL_LIBRARY_ID, sourceType: .LOCAL)
extension FormatType {
  func localImportFormatSpec() -> LocalImportFormatSpec {
    switch self { case .CBZ, .CBR: comicLocalImportFormatSpec; case .EPUB: epubLocalImportFormatSpec; case .PDF: pdfLocalImportFormatSpec }
  }
  func localImportTitleFallback(_ displayName: String) -> String {
    switch self {
    case .CBZ, .CBR: displayName.comicArchiveTitle()
    case .EPUB: displayName.removeSuffixIgnoreCase(".epub")
    case .PDF: displayName.removeSuffixIgnoreCase(".pdf")
    }
  }
}
func isEpubDocument(_ displayName: String, _ contentType: String?) -> Bool {
  displayName.endsWithIgnoreCase(".epub") || contentType.map { caseInsensitiveCompare($0, IMPORTED_EPUB_MIMETYPE) == 0 } == true
}
func isPdfDocument(_ displayName: String, _ contentType: String?) -> Bool {
  displayName.endsWithIgnoreCase(".pdf") || contentType.map { caseInsensitiveCompare($0, IMPORTED_PDF_MIMETYPE) == 0 } == true
}
extension String {
  func comicArchiveTitle() -> String { removeSuffixIgnoreCase(".cbz").removeSuffixIgnoreCase(".cbr") }
  func endsWithIgnoreCase(_ suffix: String) -> Bool {
    utf16.count >= suffix.utf16.count && CoreModel.caseInsensitiveCompare(String(decoding: utf16.suffix(suffix.utf16.count), as: UTF16.self), suffix) == 0
  }
  func removeSuffixIgnoreCase(_ suffix: String) -> String {
    endsWithIgnoreCase(suffix) ? String(decoding: utf16.dropLast(suffix.utf16.count), as: UTF16.self) : self
  }
  func toFormatTypeOrNull() -> FormatType? { FormatType.allCases.first { textEquals($0.rawValue, self) } }
}

extension LocalImportFormatSpec {
  static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.idPrefix, rhs.idPrefix) && textEquals(lhs.libraryId, rhs.libraryId) && lhs.sourceType == rhs.sourceType
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(idPrefix)); hasher.combine(textKey(libraryId)); hasher.combine(sourceType)
  }
}
