import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataLocal
import Foundation
import Testing

private enum ColdImportError: Error { case unavailable }

private struct UnavailableImports: AppStartupTasks {
  func initialize() async throws { throw ColdImportError.unavailable }
}

struct ColdLocalReaderTests {
  @Test func restoredPDFResolvesBeforeTheFirstCatalogPublication() async throws {
    let fixture = try ComicFixture("cold-import", nil, .PDF, ext: "pdf")
    defer { fixture.clean() }
    let imports = fixture.root.appendingPathComponent("Imports")
    let dao = ImportedComicArchiveDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let startup = ReaderTestStartup()
    func newRepository() -> LocalDocumentRepository {
      LocalDocumentRepository(
        importsDirectory: imports, cacheDirectory: fixture.root, filesDirectory: fixture.root,
        importedComicArchiveDao: dao, appStartupTasks: startup, scope: fixture.scope)
    }
    try Data("%PDF-1.7".utf8).write(to: fixture.file)
    let original = newRepository()
    let item = try #require(try await original.import(url: fixture.file))
    let url = try #require(original.getDocumentUri(item: item))
    let cold = newRepository()
    let resolver = ReaderDocumentResolver(
      localDocumentRepository: cold, remoteDownloadDataSources: [], documentReadCaches: [:])
    #expect(cold.getDocumentUri(item: item) == nil)
    #expect(try await resolver.resolve(item: item) == url)
    #expect(cold.isHydratedFlow.value)
    #expect(try await resolver.resolve(item: item) == url)
  }

  @Test func absentLocalBookFinishesAfterAnEmptyCatalogLoad() async throws {
    let fixture = try ComicFixture("empty", nil)
    defer { fixture.clean() }
    let cold = LocalDocumentRepository(
      importsDirectory: fixture.root, cacheDirectory: fixture.root, filesDirectory: fixture.root,
      importedComicArchiveDao: ImportedComicArchiveDao(database: try UnifiedReaderDatabaseFactory.inMemory()),
      scope: fixture.scope)
    let resolver = ReaderDocumentResolver(
      localDocumentRepository: cold, remoteDownloadDataSources: [], documentReadCaches: [:])
    #expect(try await resolver.resolve(item: persistenceItem(source: .LOCAL, format: .EPUB)) == nil)
    #expect(cold.isHydratedFlow.value)
  }

  @Test func localStartupFailurePropagatesWithoutBlockingRemoteReading() async throws {
    let fixture = try ComicFixture("remote", nil)
    defer { fixture.clean() }
    let cold = LocalDocumentRepository(
      importsDirectory: fixture.root, cacheDirectory: fixture.root, filesDirectory: fixture.root,
      importedComicArchiveDao: ImportedComicArchiveDao(database: try UnifiedReaderDatabaseFactory.inMemory()),
      appStartupTasks: UnavailableImports(), scope: fixture.scope)
    let resolver = ReaderDocumentResolver(
      localDocumentRepository: cold, remoteDownloadDataSources: [], documentReadCaches: [:])
    #expect(try await resolver.resolve(item: persistenceItem(source: .KAVITA, format: .PDF)) == nil)
    await #expect(throws: ColdImportError.unavailable) {
      try await resolver.resolve(item: persistenceItem(source: .LOCAL, format: .PDF))
    }
    #expect(!cold.isHydratedFlow.value)
  }
}
