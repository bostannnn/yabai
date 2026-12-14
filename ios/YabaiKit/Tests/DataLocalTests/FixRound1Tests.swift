import CoreDatabase
import FeatureReaderComics
import Foundation
import Synchronization
import Testing
@testable import DataLocal

// Deliberately ignores task cancellation: the DAO can finish its I/O normally after cancellation.
private actor FixRound1Gate {
  private var opened = false
  private var waiters: [CheckedContinuation<Void, Never>] = []
  func wait() async {
    if opened { return }
    await withCheckedContinuation { waiters.append($0) }
  }
  func open() {
    opened = true
    let pending = waiters
    waiters.removeAll()
    for continuation in pending { continuation.resume() }
  }
}

private struct FixRound1Dao: LocalDocumentDao {
  let base: RepositoryImportedComicArchiveDao
  var beforeRead: @Sendable () async -> Void = {}
  var afterInsert: @Sendable () async -> Void = {}
  var beforeDelete: @Sendable () async -> Void = {}
  var afterDelete: @Sendable () async -> Void = {}
  func getAll() async throws -> [ImportedComicArchiveEntity] {
    await beforeRead()
    return try await base.getAll()
  }
  func insertOrReplace(entity: ImportedComicArchiveEntity) async throws {
    try await base.insertOrReplace(entity: entity)
    await afterInsert()
  }
  func deleteByItemId(itemId: String) async throws {
    await beforeDelete()
    try await base.deleteByItemId(itemId: itemId)
    await afterDelete()
  }
}

private final class FixRound1CoverSupport: LocalDocumentCoverSupport {
  let attachments = Mutex(0)
  let cancelDuringMapping: Mutex<Bool>
  init(cancelDuringMapping: Bool = false) { self.cancelDuringMapping = Mutex(cancelDuringMapping) }
  func resolvePersistedCoverUri(itemId: String, coverFileName: String?) -> String? {
    let cancel = cancelDuringMapping.withLock { value in
      let result = value
      value = false
      return result
    }
    if cancel { withUnsafeCurrentTask { $0?.cancel() } }
    return nil
  }
  func attach(record: LocalDocumentRecord, forceRefresh: Bool) async throws -> LocalDocumentRecord {
    attachments.withLock { $0 += 1 }
    return record
  }
  func clear(itemId: String) {}
}

struct FixRound1Tests {
  @Test("fix round 1: removal racing a reimport never leaves a row without its copy")
  func copyRemoveRace() async throws {
    let folders = try LocalTestFolders(), base = RepositoryImportedComicArchiveDao()
    let deleting = FixRound1Gate(), allowDelete = FixRound1Gate(), importing = FixRound1Gate()
    let dao = FixRound1Dao(base: base, beforeDelete: {
      await deleting.open()
      await allowDelete.wait()
    })
    let repository = LocalDocumentRepository(importsDirectory: folders.imports, cacheDirectory: folders.cache,
      filesDirectory: folders.files, importedComicArchiveDao: dao, scope: folders.scope)
    let source = try folders.file("Book.pdf")
    let item = try #require(try await repository.import(url: source))
    try await repository.awaitCoverWarmups()
    let owned = try #require(repository.getDocumentUri(item: item))
    let originalInode = try inode(owned)
    let removal = Task { try await repository.removeById(itemId: item.id) }
    await deleting.wait()
    let reimport = Task {
      await importing.open()
      return try await repository.import(url: source)
    }
    await importing.wait()
    // The old implementation installs its replacement while deletion is gated. With the fix,
    // import waits on the shared lock instead. Bound observation so that both versions finish.
    var replacedWhileDeleting = false
    for _ in 0..<10_000 {
      if try inode(owned) != originalInode { replacedWhileDeleting = true; break }
      await Task.yield()
    }
    await allowDelete.open()
    #expect(try await removal.value)
    let reimported = try #require(try await reimport.value)
    try await repository.awaitCoverWarmups()
    #expect(reimported.id == item.id)
    let rowExists = base.getByItemId(item.id) != nil
    let fileExists = FileManager.default.fileExists(atPath: owned.path)
    #expect(rowExists == fileExists, "A surviving row must have its owned copy; a removed item must have neither")
    #expect(!replacedWhileDeleting, "Installation must wait until removal releases the import lock")
    if rowExists { #expect(try Data(contentsOf: owned) == Data(contentsOf: source)) }
  }

  @Test("fix round 1: hydration cancelled during DAO read publishes nothing and schedules no warmup")
  func cancelledHydrate() async throws {
    let folders = try LocalTestFolders(), base = RepositoryImportedComicArchiveDao()
    try await base.insertOrReplace(entity: row("pdf-legacy"))
    let reading = FixRound1Gate(), allowRead = FixRound1Gate()
    let dao = FixRound1Dao(base: base, beforeRead: {
      await reading.open()
      await allowRead.wait()
    })
    let covers = FixRound1CoverSupport()
    let repository = repository(folders, dao: dao, covers: covers)
    let hydration = Task { try await repository.hydrate() }
    await reading.wait()
    hydration.cancel()
    await allowRead.open()
    await expectCancellation(hydration)
    try await checkCancelledHydration(repository, covers: covers)
    try await repository.hydrate()
    try await repository.awaitCoverWarmups()
    #expect(repository.isHydratedFlow.value)
    #expect(repository.getImportedItems().map(\.id) == ["pdf-legacy"])
    #expect(covers.attachments.withLock { $0 } == 1)
  }

  @Test("fix round 1: hydration cancelled during row mapping publishes nothing and schedules no warmup")
  func cancelledMapping() async throws {
    let folders = try LocalTestFolders(), base = RepositoryImportedComicArchiveDao()
    try await base.insertOrReplace(entity: row("pdf-legacy"))
    let covers = FixRound1CoverSupport(cancelDuringMapping: true)
    let repository = repository(folders, dao: base, covers: covers)
    let hydration = Task { try await repository.hydrate() }
    await expectCancellation(hydration)
    try await checkCancelledHydration(repository, covers: covers)
    try await repository.hydrate()
    try await repository.awaitCoverWarmups()
    #expect(repository.isHydratedFlow.value)
    #expect(repository.getImportedItems().map(\.id) == ["pdf-legacy"])
    #expect(covers.attachments.withLock { $0 } == 1)
  }

  @Test("fix round 1: upsert cancelled during DAO insert reconciles committed state before throwing")
  func cancelledUpsert() async throws {
    let base = RepositoryImportedComicArchiveDao(), inserted = FixRound1Gate(), allowReturn = FixRound1Gate()
    let dao = FixRound1Dao(base: base, afterInsert: {
      await inserted.open()
      await allowReturn.wait()
    })
    let store = LocalDocumentStore(importedComicArchiveDao: dao), record = sampleRecord(format: .PDF)
    let upsert = Task { try await store.upsert(record: record) }
    await inserted.wait()
    upsert.cancel()
    await allowReturn.open()
    await expectCancellation(upsert)
    #expect(base.getByItemId(record.id) != nil)
    #expect(store.findRecord(itemId: record.id) == record)
    #expect(store.importedItemsFlow.value.map(\.id) == [record.id])
  }

  @Test("fix round 1: remove cancelled during DAO delete reconciles committed state before throwing")
  func cancelledRemove() async throws {
    let base = RepositoryImportedComicArchiveDao(), deleted = FixRound1Gate(), allowReturn = FixRound1Gate()
    let dao = FixRound1Dao(base: base, afterDelete: {
      await deleted.open()
      await allowReturn.wait()
    })
    let store = LocalDocumentStore(importedComicArchiveDao: dao), record = sampleRecord(format: .PDF)
    try await store.upsert(record: record)
    let removal = Task { _ = try await store.remove(itemId: record.id) }
    await deleted.wait()
    removal.cancel()
    await allowReturn.open()
    await expectCancellation(removal)
    #expect(base.getByItemId(record.id) == nil)
    #expect(store.findRecord(itemId: record.id) == nil)
    #expect(store.importedItemsFlow.value.isEmpty)
  }

  private func inode(_ url: URL) throws -> UInt64 {
    try #require(FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? NSNumber).uint64Value
  }
  private func expectCancellation(_ task: Task<Void, any Error>, sourceLocation: SourceLocation = #_sourceLocation) async {
    do {
      try await task.value
      Issue.record("Expected CancellationError", sourceLocation: sourceLocation)
    } catch is CancellationError {} catch { Issue.record(error, sourceLocation: sourceLocation) }
  }
  private func checkCancelledHydration(_ repository: LocalDocumentRepository, covers: FixRound1CoverSupport) async throws {
    try await repository.awaitCoverWarmups()
    #expect(!repository.isHydratedFlow.value)
    #expect(repository.getImportedItems().isEmpty)
    #expect(repository.importedItemsFlow.value.isEmpty)
    #expect(covers.attachments.withLock { $0 } == 0)
  }
  private func repository(_ folders: LocalTestFolders, dao: any LocalDocumentDao,
    covers: FixRound1CoverSupport) -> LocalDocumentRepository {
    LocalDocumentRepository.createForTesting(importsDirectory: folders.imports, cacheDirectory: folders.cache,
      filesDirectory: folders.files, importedComicArchiveDao: dao, appStartupTasks: TestStartupTasks(),
      scope: folders.scope, comicArchiveCodecs: [], coverSupport: covers)
  }
}
