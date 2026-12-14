import CoreCommon
import CoreDatabase
import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppCore

struct RoomReaderSessionStoreTest {
  // All tests: fake Room DAOs become recording wrappers over in-memory GRDB; advanceUntilIdle
  // becomes draining a test-owned TaskScope. Gates replace test-dispatcher pauses where required.
  @Test("startup seed reads selected item progress without marking store hydrated")
  func startupSeedReadsSelectedItemProgressWithoutMarkingStoreHydrated() async throws {
    let h = try ReaderPersistenceHarness()
    try await h.progress.dao.insertOrReplace(
      entity: ReaderProgressSnapshot(
        itemId: "comic-1", locatorType: .PAGE, page: 4, percent: 0.35, updatedAtEpochMillis: 25
      ).toEntity())
    try await h.progress.dao.insertOrReplace(
      entity: ReaderProgressSnapshot(
        itemId: "comic-2", locatorType: .PAGE, page: 8, percent: 0.75, updatedAtEpochMillis: 50
      ).toEntity())
    try await h.sessions.dao.insertOrReplace(
      entity: ReaderSessionStateEntity(
        itemId: "comic-1", page: 4, pageCount: 12, readingDirection: "LTR", pageFitMode: "FitWidth",
        spreadMode: "Auto", preferencesJson: "{}", updatedAtEpochMillis: 25))
    try await h.store.seedForStartupItemIds(itemIds: ["comic-1"])
    #expect(h.progress.getByItemIdsCalls.withLock { $0 } == [["comic-1"]])
    #expect(h.sessions.getByItemIdsCalls.withLock { $0 } == [["comic-1"]])
    #expect(h.progress.getAllCalls.withLock { $0 } == 0)
    #expect(h.sessions.getAllCalls.withLock { $0 } == 0)
    #expect(h.store.progressByItemIdFlow.value["comic-1"]?.page == 4)
    #expect(h.store.progressByItemIdFlow.value["comic-2"] == nil)
    #expect(h.store.sessionByItemIdFlow.value["comic-1"]?.pageCount == 12)
    #expect(!h.store.isHydratedFlow.value)
    #expect(h.startup.calls.withLock { $0 } == 0)
  }
  @Test("back to back session updates persist latest merged preferences")
  func backToBackSessionUpdatesPersistLatestMergedPreferences() async throws {
    let h = try ReaderPersistenceHarness()
    #expect(!h.store.isHydratedFlow.value)
    try await h.store.hydrate()
    h.store.updateSession(item: persistenceItem(), preferences: ["readingDirection": "RTL"])
    h.store.updateSession(
      item: persistenceItem(), preferences: ["pageFitMode": "FitWidth", "spreadMode": "Auto"])
    try await h.drain()
    let persisted = try persistenceSingle(await h.sessions.dao.getAll())
    #expect(persisted.readingDirection == "RTL")
    #expect(persisted.pageFitMode == "FitWidth")
    #expect(persisted.spreadMode == "Auto")
    #expect(
      ModelStringSet(persisted.preferencesJson.toReaderPreferencesMap().keys) == [
        "readingDirection", "pageFitMode", "spreadMode",
      ])
  }
  @Test("clear item removes stored progress and session")
  func clearItemRemovesStoredProgressAndSession() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    try await h.store.hydrate()
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 2), pageCount: 12)
    try await h.drain()
    h.store.clearItem(itemId: item.id)
    try await h.drain()
    #expect(h.store.getProgress(item: item) == nil)
    #expect(h.store.getSession(item: item) == nil)
    #expect(try await h.progress.dao.getAll().isEmpty)
    #expect(try await h.sessions.dao.getAll().isEmpty)
  }
  @Test("flush pending writes persists queued progress")
  func flushPendingWritesPersistsQueuedProgress() async throws {
    let h = try ReaderPersistenceHarness()
    try await h.store.hydrate()
    h.store.saveProgress(
      item: persistenceItem(), locator: ReaderLocator(locatorType: .PAGE, page: 4), pageCount: 12)
    try await h.store.flushPendingWrites()
    #expect(try persistenceSingle(await h.progress.dao.getAll()).page == 4)
    try await h.drain()
  }
  @Test("request flush pending writes drains queued progress without blocking caller")
  func requestFlushPendingWritesDrainsQueuedProgressWithoutBlockingCaller() async throws {
    let h = try ReaderPersistenceHarness()
    try await h.store.hydrate()
    h.store.saveProgress(
      item: persistenceItem(), locator: ReaderLocator(locatorType: .PAGE, page: 4), pageCount: 12)
    h.store.requestFlushPendingWrites()
    try await h.drain()
    #expect(try persistenceSingle(await h.progress.dao.getAll()).page == 4)
  }
  @Test("clear item drops queued session upsert instead of recreating default row")
  func clearItemDropsQueuedSessionUpsertInsteadOfRecreatingDefaultRow() async throws {
    let h = try ReaderPersistenceHarness()
    try await h.store.hydrate()
    // Hold startup so the queued write cannot run before clear, like Kotlin's test dispatcher.
    let gate = ReaderTestGate()
    h.startup.action.withLock { $0 = { _ in try? await gate.wait() } }
    h.store.updateSession(item: persistenceItem(), pageCount: 12)
    h.store.clearItem(itemId: persistenceItem().id)
    gate.open()
    try await h.drain()
    #expect(h.sessions.insertCalls.withLock { $0.isEmpty })
    #expect(try await h.sessions.dao.getAll().isEmpty)
  }
  @Test("replace session persists cleared local reader position without dropping other preferences")
  func replaceSessionPersistsClearedLocalReaderPositionWithoutDroppingOtherPreferences()
    async throws
  {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    try await h.store.hydrate()
    h.store.updateSession(
      item: item,
      preferences: [
        "readerMode": "VerticalScroll", "resumeAnchorPage": "17", "resumeSegment": "Full",
      ])
    try await h.drain()
    h.store.replaceSession(
      itemId: item.id,
      replacement: ReaderSessionSnapshot(
        itemId: item.id, preferences: ["readerMode": "VerticalScroll"]))
    try await h.drain()
    let preferences = try persistenceSingle(await h.sessions.dao.getAll()).preferencesJson
      .toReaderPreferencesMap()
    #expect(preferences["readerMode"] == "VerticalScroll")
    #expect(preferences["resumeAnchorPage"] == nil)
    #expect(preferences["resumeSegment"] == nil)
  }
  @Test("save progress initializes startup tasks before persisting room data")
  func saveProgressInitializesStartupTasksBeforePersistingRoomData() async throws {
    let h = try ReaderPersistenceHarness()
    h.progress.beforeInsert.withLock { $0 = { #expect(h.startup.calls.withLock { $0 } > 0) } }
    h.store.saveProgress(
      item: persistenceItem(), locator: ReaderLocator(locatorType: .PAGE, page: 1), pageCount: 8)
    try await h.drain()
    #expect(h.startup.calls.withLock { $0 } > 0)
    #expect(try await h.progress.dao.getAll().count == 1)
    h.progress.beforeInsert.withLock { $0 = {} }
  }
  @Test("replace progress persists newer local snapshot when save arrives before writer runs")
  func replaceProgressPersistsNewerLocalSnapshotWhenSaveArrivesBeforeWriterRuns() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    h.startup.action.withLock {
      $0 = { count in
        if count == 2 {
          h.store.saveProgress(
            item: item, locator: ReaderLocator(locatorType: .PAGE, page: 7), syncState: .DIRTY,
            updatedAtEpochMillis: 456)
          await Task.yield()
        }
      }
    }
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 3), syncState: .DIRTY,
      updatedAtEpochMillis: 123)
    try await h.drain()
    let expected = try #require(h.store.getProgress(item: item))
    var clean = expected
    clean.syncState = .CLEAN
    #expect(try await h.store.replaceProgressIfCurrent(expected: expected, replacement: clean))
    try await h.drain()
    let saved = try persistenceSingle(await h.progress.dao.getAll())
    #expect(saved.page == 7)
    #expect(saved.syncState == "DIRTY")
    #expect(saved.updatedAtEpochMillis == 456)
    h.startup.action.withLock { $0 = { _ in } }
  }
  @Test("clear item wins when it lands during session merge")
  func clearItemWinsWhenItLandsDuringSessionMerge() async throws {
    // Swift's concrete value map cannot override entries to block. Exercise both callers
    // concurrently, preserving the final-state assertions; repeat with a fresh item each time.
    let h = try ReaderPersistenceHarness()
    for index in 0..<100 {
      let id = "comic-\(index)"
      await withTaskGroup(of: Void.self) { group in
        group.addTask {
          h.store.updateSession(itemId: id, pageCount: 12, preferences: ["pageFitMode": "FitWidth"])
        }
        group.addTask { h.store.clearItem(itemId: id) }
      }
      #expect(h.store.sessionByItemIdFlow.value[id] == nil)
    }
    try await h.drain()
    #expect(try await h.sessions.dao.getAll().isEmpty)
  }
  @Test("save progress after clear item is ignored")
  func saveProgressAfterClearItemIsIgnored() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    try await h.store.hydrate()
    h.store.clearItem(itemId: item.id)
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 4), pageCount: 12)
    try await h.drain()
    #expect(h.store.getProgress(item: item) == nil)
    #expect(h.store.getSession(item: item) == nil)
    #expect(try await h.progress.dao.getAll().isEmpty)
    #expect(try await h.sessions.dao.getAll().isEmpty)
  }
  @Test("update session after clear item is ignored until item is restored")
  func updateSessionAfterClearItemIsIgnoredUntilItemIsRestored() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    try await h.store.hydrate()
    h.store.clearItem(itemId: item.id)
    h.store.updateSession(itemId: item.id, pageCount: 12, preferences: ["pageFitMode": "FitWidth"])
    try await h.drain()
    #expect(h.store.getSession(item: item) == nil)
    #expect(try await h.sessions.dao.getAll().isEmpty)
    h.store.restoreItem(itemId: item.id)
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 5), pageCount: 12)
    try await h.drain()
    #expect(h.store.getProgress(item: item)?.page == 5)
    #expect(h.store.getSession(item: item)?.pageCount == 12)
    #expect(try await h.progress.dao.getAll().count == 1)
    #expect(try await h.sessions.dao.getAll().count == 1)
  }
  @Test("restore before queued delete drains keeps newly persisted reader state")
  func restoreBeforeQueuedDeleteDrainsKeepsNewlyPersistedReaderState() async throws {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    let started = ReaderTestGate()
    let release = ReaderTestGate()
    h.startup.action.withLock {
      $0 = { count in
        if count == 1 {
          started.open()
          try? await release.wait()
        }
      }
    }
    h.store.clearItem(itemId: item.id)
    try await started.wait()
    #expect(started.opened.value)
    h.store.restoreItem(itemId: item.id)
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 6), pageCount: 12)
    // Let the new writes finish before releasing the old delete.
    try await waitForReaderValue {
      let progress = try await h.progress.dao.getAll()
      let sessions = try await h.sessions.dao.getAll()
      return progress.first?.page == 6 && sessions.first?.pageCount == 12
    }
    release.open()
    try await h.drain()
    #expect(h.store.getProgress(item: item)?.page == 6)
    #expect(h.store.getSession(item: item)?.pageCount == 12)
    #expect(try persistenceSingle(await h.progress.dao.getAll()).page == 6)
    #expect(try persistenceSingle(await h.sessions.dao.getAll()).pageCount == 12)
  }
  @Test(
    "restore before queued delete drains still clears stale persisted reader state when no new writes arrive"
  )
  func restoreBeforeQueuedDeleteDrainsStillClearsStalePersistedReaderStateWhenNoNewWritesArrive()
    async throws
  {
    let h = try ReaderPersistenceHarness()
    let item = persistenceItem()
    h.store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 4), pageCount: 12)
    try await h.drain()
    // Two writes (progress and session) both initialize on Swift too. Install the gate AFTER
    // initial persistence instead of relying on Kotlin's brittle absolute call number 2.
    let started = ReaderTestGate()
    let release = ReaderTestGate()
    h.startup.action.withLock {
      $0 = { _ in
        started.open()
        try? await release.wait()
      }
    }
    h.store.clearItem(itemId: item.id)
    try await started.wait()
    #expect(started.opened.value)
    h.store.restoreItem(itemId: item.id)
    release.open()
    try await h.drain()
    #expect(h.store.getProgress(item: item) == nil)
    #expect(h.store.getSession(item: item) == nil)
    #expect(try await h.progress.dao.getAll().isEmpty)
    #expect(try await h.sessions.dao.getAll().isEmpty)
  }
}
func waitForReaderValue(_ predicate: () async throws -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(10))
  while try await !predicate() {
    if ContinuousClock.now >= deadline { throw PersistenceTestError.timeout }
    try await Task.sleep(for: .milliseconds(1))
  }
}
