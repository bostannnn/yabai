import AppCore
import CoreDatabase
import CoreModel
import DataLocal
import FeatureDownloads
import Foundation
import Testing

private struct OfflinePDFDownload: RemoteItemDownloadDataSource {
  let sourceType = SourceType.GRIMMORY
  let file: URL

  func storedDocumentUri(item: ReadableItem) -> URL? {
    FileManager.default.fileExists(atPath: file.path) ? file : nil
  }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    Issue.record("Resolving an offline book must only consult stored downloads")
    return nil
  }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet { [] }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}

private struct OfflineReadCache: SourceDocumentReadCache {
  let file: URL
  let lookups = CurrentValueFlow<[ReadableItem]>([])

  func hasCachedDocument(_ item: ReadableItem) -> Bool {
    FileManager.default.fileExists(atPath: file.path)
  }

  func documentUriForReading(_ item: ReadableItem) async throws -> URL? {
    lookups.update { $0.append(item) }
    return hasCachedDocument(item) ? file : nil
  }
}

@Suite("Finding 2 · Reader document selection")
struct ReaderDocumentResolverTest {
  @Test func offlineGrimmoryPDFResolvesNothingThenReadCacheThenStoredDownload() async throws {
    let item = ReadableItem(
      id: "book.pdf", sourceType: .GRIMMORY, libraryId: "library", remoteId: "42",
      remoteFileId: "99", title: "Test", format: .PDF)
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let cache = OfflineReadCache(file: root.appendingPathComponent("cached.pdf"))
    let download = OfflinePDFDownload(file: root.appendingPathComponent("download.pdf"))
    let resolver = ReaderDocumentResolver(
      localDocumentRepository: LibraryTestDocuments(),
      remoteDownloadDataSources: [LibraryTestDownloads([item.id]), download],
      documentReadCaches: [.GRIMMORY: cache])

    #expect(try await resolver.resolve(item: item) == nil)
    try Data("%PDF-1.7".utf8).write(to: cache.file)
    #expect(try await resolver.resolve(item: item) == cache.file)
    try Data("%PDF-1.7".utf8).write(to: download.file)
    #expect(try await resolver.resolve(item: item) == download.file)
    #expect(cache.lookups.value == [item, item])
  }

  @Test func onlyFirstSupportingDownloadIsConsultedBeforeReadCache() async throws {
    let item = readerRemoteItem(.GRIMMORY, .PDF, title: "Offline")
    let resolver = ReaderDocumentResolver(
      localDocumentRepository: LibraryTestDocuments(),
      remoteDownloadDataSources: [
        LibraryTestDownloads(source: .GRIMMORY), LibraryTestDownloads([item.id], source: .GRIMMORY),
      ], documentReadCaches: [:])
    #expect(try await resolver.resolve(item: item) == nil)
  }

  @Test func importedLocalCBZResolvesToImportBeforeDownloadOrCache() async throws {
    let archive = try ComicFixture("local", 2)
    defer { archive.clean() }
    let page = try comicTestPNG()
    try await archive.zip([("1.png", page), ("2.png", page)])
    let imports = archive.root.appendingPathComponent("Documents")
    let documents = LocalDocumentRepository(
      importsDirectory: imports, cacheDirectory: archive.root, filesDirectory: archive.root,
      importedComicArchiveDao: ImportedComicArchiveDao(database: try UnifiedReaderDatabaseFactory.inMemory()),
      scope: archive.scope)
    let item = try #require(try await documents.import(url: archive.file))
    #expect(item.sourceType == .LOCAL && item.isLocalImport && item.format == .CBZ)
    let cache = OfflineReadCache(file: archive.file)
    let resolver = ReaderDocumentResolver(
      localDocumentRepository: documents,
      remoteDownloadDataSources: [LibraryTestDownloads([item.id], source: .LOCAL)],
      documentReadCaches: [.LOCAL: cache])
    #expect(try await resolver.resolve(item: item) == imports.appendingPathComponent(archive.file.lastPathComponent))
    #expect(cache.lookups.value.isEmpty)
  }
}
