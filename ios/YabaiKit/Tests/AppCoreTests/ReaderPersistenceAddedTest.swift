import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppCore

struct ReaderPersistenceAddedTest {
  @Test("Added: hydration keeps newer memory values and ignores tombstoned persisted rows")
  func addedHydrationMergeAndSingleInitialization() async throws {
    let h = try ReaderPersistenceHarness()
    let entered = ReaderTestGate()
    let release = ReaderTestGate()
    for id in ["existing", "deleted", "persisted"] {
      try await h.progress.dao.insertOrReplace(
        entity: ReaderProgressSnapshot(
          itemId: id, locatorType: .PAGE, page: 1, updatedAtEpochMillis: 1
        ).toEntity())
      try await h.sessions.dao.insertOrReplace(
        entity: ReaderSessionSnapshot(itemId: id, pageCount: 12).toEntity(clock: { 1 }))
    }
    h.progress.beforeRead.withLock {
      $0 = {
        entered.open()
        try await release.wait()
      }
    }
    let hydration = Task { try await h.store.hydrate() }
    try await entered.wait()
    let writes = ReaderTestGate()
    h.startup.action.withLock { $0 = { _ in try? await writes.wait() } }
    h.store.saveProgress(
      item: persistenceItem("existing"), locator: ReaderLocator(locatorType: .PAGE, page: 8),
      pageCount: 25, updatedAtEpochMillis: 2)
    h.store.clearItem(itemId: "deleted")
    let secondHydration = Task { try await h.store.hydrate() }
    release.open()
    try await hydration.value
    try await secondHydration.value
    #expect(h.store.isHydratedFlow.value)
    #expect(h.progress.getAllCalls.withLock { $0 } == 1)
    #expect(h.sessions.getAllCalls.withLock { $0 } == 1)
    #expect(h.store.progressByItemIdFlow.value["existing"]?.page == 8)
    #expect(h.store.sessionByItemIdFlow.value["existing"]?.pageCount == 25)
    #expect(h.store.progressByItemIdFlow.value["deleted"] == nil)
    #expect(h.store.sessionByItemIdFlow.value["deleted"] == nil)
    #expect(h.store.progressByItemIdFlow.value["persisted"]?.page == 1)
    #expect(h.store.sessionByItemIdFlow.value["persisted"]?.pageCount == 12)
    writes.open()
    try await h.drain()
  }
  @Test("Added: startup seeding deduplicates IDs and uses 900-bind chunks")
  func addedStartupSeedingChunksAndDeduplicates() async throws {
    let h = try ReaderPersistenceHarness()
    let ids = (0..<1801).map { "item-\($0)" }
    try await h.store.seedForStartupItemIds(itemIds: ids + ["item-0", "item-900"])
    let expected = [Array(ids[0..<900]), Array(ids[900..<1800]), ["item-1800"]]
    #expect(h.progress.getByItemIdsCalls.withLock { $0 } == expected)
    #expect(h.sessions.getByItemIdsCalls.withLock { $0 } == expected)
    #expect(!h.store.isHydratedFlow.value)
    #expect(h.startup.calls.withLock { $0 } == 0)
    try await h.store.seedForStartupItemIds(itemIds: [])
    #expect(h.progress.getByItemIdsCalls.withLock { $0.count } == 3)
  }
  @Test("Added: failed startup progress read still seeds sessions")
  func addedStartupSeedReadFailureIsIndependent() async throws {
    let h = try ReaderPersistenceHarness()
    try await h.sessions.dao.insertOrReplace(
      entity: ReaderSessionSnapshot(itemId: "comic-1", pageCount: 18).toEntity(clock: { 1 }))
    h.progress.beforeRead.withLock { $0 = { throw PersistenceTestError.expected } }
    try await h.store.seedForStartupItemIds(itemIds: ["comic-1"])
    #expect(h.store.progressByItemIdFlow.value.isEmpty)
    #expect(h.store.sessionByItemIdFlow.value["comic-1"]?.pageCount == 18)
    #expect(!h.store.isHydratedFlow.value)
  }
  @Test("Added: startup seed propagates cancellation without reading the next DAO")
  func addedStartupSeedCancellation() async throws {
    let h = try ReaderPersistenceHarness()
    h.progress.beforeRead.withLock { $0 = { throw CancellationError() } }
    do {
      try await h.store.seedForStartupItemIds(itemIds: ["comic-1"])
      Issue.record("Expected cancellation")
    } catch { #expect(error is CancellationError) }
    #expect(h.sessions.getByItemIdsCalls.withLock { $0.isEmpty })
    #expect(!h.store.isHydratedFlow.value)
  }
  @Test("Added: cancelling a flush interrupts its join without cancelling the queued writer")
  func addedFlushCancellationDoesNotCancelWriter() async throws {
    let h = try ReaderPersistenceHarness()
    let entered = ReaderTestGate()
    let release = ReaderTestGate()
    h.startup.action.withLock {
      $0 = { _ in
        entered.open()
        try? await release.wait()
      }
    }
    h.store.saveProgress(
      item: persistenceItem(), locator: ReaderLocator(locatorType: .PAGE, page: 9))
    try await entered.wait()
    let flushing = Task { try await h.store.flushPendingWrites() }
    flushing.cancel()
    do {
      try await flushing.value
      Issue.record("Expected cancellation")
    } catch { #expect(error is CancellationError) }
    #expect(try await h.progress.dao.getAll().isEmpty)
    release.open()
    try await h.drain()
    #expect(try persistenceSingle(await h.progress.dao.getAll()).page == 9)
  }
  @Test("Added: cancelling the caller scope completes tracked writers and allows flush to drain")
  func addedScopeCancellationDrainsTrackedWrites() async throws {
    let h = try ReaderPersistenceHarness()
    let entered = ReaderTestGate()
    let release = ReaderTestGate()
    h.startup.action.withLock {
      $0 = { _ in
        entered.open()
        try? await release.wait()
      }
    }
    h.store.saveProgress(
      item: persistenceItem(), locator: ReaderLocator(locatorType: .PAGE, page: 9))
    try await entered.wait()
    h.scope.cancel()
    try await h.store.flushPendingWrites()
    try await h.drain()
    #expect(try await h.progress.dao.getAll().isEmpty)
  }
  @Test("Added: literal item IDs remain distinct in progress, holds and tombstones")
  func addedLiteralKeys() async throws {
    let h = try ReaderPersistenceHarness()
    let composed = persistenceItem("caf\u{e9}")
    let decomposed = persistenceItem("cafe\u{301}")
    h.store.saveProgress(
      item: composed, locator: ReaderLocator(locatorType: .PAGE, page: 1), isFinished: true)
    h.store.saveProgress(item: decomposed, locator: ReaderLocator(locatorType: .PAGE, page: 2))
    #expect(h.store.progressByItemIdFlow.value.count == 2)
    #expect(
      h.store.progressByItemIdFlow.value.heldAtBookEnd(openItemIds: [composed.id, decomposed.id])
        == [composed.id])
    h.store.clearItem(itemId: composed.id)
    #expect(h.store.getProgress(item: decomposed)?.page == 2)
    try await h.drain()
    #expect(try persistenceSingle(await h.progress.dao.getAll()).page == 2)
  }
}
