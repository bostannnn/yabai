import CoreDatabase
import CoreModel
import Foundation
import Synchronization
import Testing
@testable import DataLocal

private struct ImportCommitDao: LocalDocumentDao {
  let base = RepositoryImportedComicArchiveDao()
  var afterRead: @Sendable () async throws -> Void = {}
  var afterWrite: @Sendable () -> Void = {}

  func getAll() async throws -> [ImportedComicArchiveEntity] {
    let rows = try await base.getAll()
    try await afterRead()
    return rows
  }
  func getByItemId(itemId: String) async throws -> ImportedComicArchiveEntity? {
    base.getByItemId(itemId)
  }
  func insertOrReplace(entity: ImportedComicArchiveEntity) async throws {
    try await base.insertOrReplace(entity: entity)
    afterWrite()
  }
  func deleteByItemId(itemId: String) async throws {
    try await base.deleteByItemId(itemId: itemId)
    afterWrite()
  }
}

struct LocalImportTransactionTests {
  private func repository(_ folders: LocalTestFolders, dao: any LocalDocumentDao,
    onImported: @escaping @Sendable (String) -> Void = { _ in }) -> LocalDocumentRepository {
    LocalDocumentRepository(importsDirectory: folders.imports, cacheDirectory: folders.cache,
      filesDirectory: folders.files, importedComicArchiveDao: dao, scope: folders.scope, onItemImported: onImported)
  }

  @Test("An interrupted or rejected write rolls back its copy and cover and can be retried")
  func rejectedWrite() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao()
    let source = try await folders.zip("Book.cbz", entries: [("001.png", testPng)])
    let repo = folders.repository(dao: dao)
    let staging = folders.cache.appendingPathComponent("local-import-staging")
    let covers = folders.files.appendingPathComponent("imported-cover-cache")
    for cancel in [false, true] {
      dao.beforeInsert.withLock { hook in
        hook = {
          if cancel { throw CancellationError() }
          throw CocoaError(.fileWriteOutOfSpace)
        }
      }
      do {
        _ = try await repo.import(url: source)
        Issue.record("The DAO rejected this import")
      } catch is CancellationError { #expect(cancel) }
      catch CocoaError.fileWriteOutOfSpace { #expect(!cancel) }
      #expect(try await dao.getAll().isEmpty)
      #expect(repo.getImportedItems().isEmpty)
      for folder in [folders.imports, staging, covers] {
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
      }
    }
    dao.beforeInsert.withLock { $0 = nil }
    let item = try #require(try await repo.import(url: source))
    #expect(repo.getDocumentUri(item: item)?.lastPathComponent == "Book.cbz")
    #expect(item.coverUrl != nil)
  }

  @Test("A failed reimport keeps the existing copy and its persisted cover")
  func rejectedReplacement() async throws {
    let folders = try LocalTestFolders(), dao = RepositoryImportedComicArchiveDao()
    let source = try await folders.zip("Book.cbz", entries: [("001.png", testPng)])
    let repo = folders.repository(dao: dao)
    let first = try #require(try await repo.import(url: source))
    let copy = try #require(repo.getDocumentUri(item: first))
    let cover = try #require(first.coverUrl.flatMap(URL.init(string:)))
    dao.beforeInsert.withLock { $0 = { throw CancellationError() } }
    for url in [source, copy] {
      await #expect(throws: CancellationError.self) { try await repo.import(url: url) }
      #expect(try Data(contentsOf: cover) == testPng)
      #expect(try Data(contentsOf: copy) == Data(contentsOf: source))
      #expect(dao.getByItemId(first.id)?.coverFileName == cover.lastPathComponent)
      #expect(try FileManager.default.contentsOfDirectory(atPath: cover.deletingLastPathComponent().path) == [cover.lastPathComponent])
    }
  }

  @Test("A failed staging write propagates as an I/O error")
  func stagingFailure() async throws {
    let folders = try LocalTestFolders(), repo = folders.repository()
    try Data([1]).write(to: folders.cache.appendingPathComponent("local-import-staging"))
    let source = try folders.file("Book.pdf")
    await #expect(throws: CocoaError.self) { try await repo.import(url: source) }
    #expect(repo.getImportedItems().isEmpty)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.imports.path).isEmpty)
  }

  @Test("Cancel after a commit still restores or clears the reader and reconciles files")
  func cancellationAfterCommit() async throws {
    let folders = try LocalTestFolders(), sessions = DeletionSessionStore()
    let dao = ImportCommitDao(afterWrite: { withUnsafeCurrentTask { $0?.cancel() } })
    let restored = Mutex<[String]>([])
    let repo = repository(folders, dao: dao) { id in restored.withLock { $0.append(id) } }
    let source = try await folders.zip("Book.cbz", entries: [("001.png", testPng)])
    let importing = Task { try await repo.import(url: source) }
    await #expect(throws: CancellationError.self) { try await importing.value }
    let item = try #require(repo.getImportedItems().first)
    #expect(restored.withLock { $0 } == [item.id])
    let copy = try #require(repo.getDocumentUri(item: item))
    let cover = try #require(item.coverUrl.flatMap(URL.init(string:)))
    #expect(try Data(contentsOf: copy) == Data(contentsOf: source))
    #expect(try Data(contentsOf: cover) == testPng)
    let service = DefaultImportedItemDeletionService(localDocumentDataSource: repo, readerSessionStore: sessions)
    let deleting = Task { try await service.delete(item: item) }
    await #expect(throws: CancellationError.self) { try await deleting.value }
    #expect(try await dao.getAll().isEmpty)
    #expect(repo.importedItemsFlow.value.isEmpty)
    #expect(sessions.cleared.withLock { $0 } == [item.id])
    for url in [copy, cover] { #expect(!FileManager.default.fileExists(atPath: url.path)) }
  }

  @Test("A cold reimport of the second same-name book reuses its numbered file offline")
  func numberedDuplicate() async throws {
    let folders = try LocalTestFolders()
    let databaseURL = folders.files.appendingPathComponent("test.sqlite")
    func openDatabase() throws -> ImportedComicArchiveDao {
      ImportedComicArchiveDao(database: try UnifiedReaderDatabaseFactory.create(at: databaseURL))
    }
    let url = try folders.file("Book.pdf")
    let first: ReadableItem, second: ReadableItem
    let other = Data("%PDF-other".utf8)
    do {
      let original = repository(folders, dao: try openDatabase())
      first = try #require(try await original.import(url: url))
      try other.write(to: url)
      second = try #require(try await original.import(url: url))
      try await original.awaitCoverWarmups()
    }
    let dao = try openDatabase()
    let restarted = repository(folders, dao: dao)
    let again = try #require(try await restarted.import(url: url))
    try await restarted.hydrate()
    try await restarted.awaitCoverWarmups()
    #expect(again.id == second.id)
    #expect(again.addedAtEpochMillis == second.addedAtEpochMillis)
    #expect(try await dao.getAll().count == 2)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folders.imports.path).count == 2)
    #expect(try await restarted.removeById(itemId: first.id))
    let afterGap = try #require(try await restarted.import(url: url))
    #expect(afterGap.id == second.id)
    try await restarted.awaitCoverWarmups()
    try FileManager.default.removeItem(at: url)
    let offline = repository(folders, dao: try openDatabase())
    try await offline.hydrate()
    try await offline.awaitCoverWarmups()
    #expect(offline.getImportedItems().map(\.id) == [second.id])
    #expect(try Data(contentsOf: #require(offline.getDocumentUri(item: second))) == other)
  }

  @Test("A stale hydration snapshot cannot revive a concurrently removed book")
  func hydrationOverlap() async throws {
    let folders = try LocalTestFolders()
    let read = CurrentValueFlow(false), allowReturn = CurrentValueFlow(false)
    let dao = ImportCommitDao(afterRead: {
      read.set(true)
      for try await allowed in allowReturn { if allowed { break } }
    })
    let repo = repository(folders, dao: dao)
    let item = try #require(try await repo.import(url: folders.file("Book.pdf")))
    try await repo.awaitCoverWarmups()
    let hydration = Task { try await repo.hydrate() }
    for try await started in read { if started { break } }
    let removal = Task { try await repo.removeById(itemId: item.id) }
    // With serialized hydration, removal waits. Bound the opportunity for the
    // old implementation to delete before the snapshot is published.
    for _ in 0..<1000 {
      if dao.base.getByItemId(item.id) == nil { break }
      await Task.yield()
    }
    allowReturn.set(true)
    try await hydration.value
    #expect(try await removal.value)
    try await repo.awaitCoverWarmups()
    #expect(repo.getImportedItems().isEmpty)
    #expect(dao.base.getByItemId(item.id) == nil)
  }

  @Test("Removing a stale import cannot recursively delete a replacement directory")
  func replacementDirectory() async throws {
    let folders = try LocalTestFolders(), repo = folders.repository()
    let item = try #require(try await repo.import(url: folders.file("Book.pdf")))
    try await repo.awaitCoverWarmups()
    let copy = try #require(repo.getDocumentUri(item: item))
    try FileManager.default.removeItem(at: copy)
    try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: false)
    let unrelated = copy.appendingPathComponent("keep.txt")
    try Data([42]).write(to: unrelated)
    #expect(try await repo.removeById(itemId: item.id))
    #expect(try Data(contentsOf: unrelated) == Data([42]))
  }
}
