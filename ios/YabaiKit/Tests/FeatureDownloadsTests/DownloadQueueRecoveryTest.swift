import CoreCommon
import CoreDatabase
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct DownloadQueueRecoveryTest {
  @Test func reopenedQueueResumesOnlyMissingFilesAndSettlesInterruptedCancel() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let url = dir.appendingPathComponent("queue.sqlite")
    do {
      let db = try UnifiedReaderDatabaseFactory.create(at: url)
      let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: db))
      try await store.putEntry(entry: testEntry(
        status: .Running, items: ["saved", "missing", "pending"], done: ["saved", "missing"]))
      try await store.putEntry(entry: testEntry("cancel", status: .Canceling, items: ["cancel"]))
      try await store.putEntry(entry: testEntry("failed", status: .Failed, items: ["failed"]))
      try db.close()
    }
    let db = try UnifiedReaderDatabaseFactory.create(at: url)
    let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: db))
    let source = TestRemoteItemDownloadDataSource(storedItemIds: ["saved"])
    let scope = TaskScope()
    defer { scope.cancel() }
    let scheduler = TaskDownloadWorkScheduler(
      scope: scope, runner: runner(store, source), monitor: TestNetworkMonitor(true))
    let queue = controller(store, source, scheduler)
    #expect(try await queue.ensureScheduled(canScheduleSource: { _ in false }) == 0)
    #expect(try await store.getEntry(entryId: "entry-1")?.status == .PausedConnectivity)
    #expect(try await store.getEntry(entryId: "cancel")?.status == .Canceled)
    #expect(try await queue.ensureScheduled() == 1)
    try await waitUntil { scheduler.workToken(entryId: "entry-1") == nil }
    #expect(try await store.getEntry(entryId: "entry-1")?.status == .Completed)
    #expect(try await store.getEntry(entryId: "failed")?.status == .Failed)
    #expect(source.downloadedItemIds == ["missing", "pending"])
  }

  @Test func malformedRowDoesNotBlockStartupOrEndQueueObservation() async throws {
    let dao = DownloadQueueDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let store = DatabaseDownloadQueueStore(downloadQueueDao: dao)
    let damaged = testEntry("damaged").toEntity().copy { $0.actionItemsEncoded = "bad|" }
    try await dao.insertOrReplace(entry: damaged)
    var snapshots = store.observeEntries().makeAsyncIterator()
    #expect(try await snapshots.next()?.entries.isEmpty == true)
    try await store.putEntry(entry: testEntry())
    #expect(try await snapshots.next()?.entries.map(\.id) == ["entry-1"])
    let scheduler = RecordingDownloadWorkScheduler()
    let queue = controller(store, TestRemoteItemDownloadDataSource(), scheduler)
    #expect(try await queue.ensureScheduled() == 1)
    #expect(scheduler.scheduledEntryIds == ["entry-1"])
    #expect(try await store.getEntry(entryId: "damaged") == nil)
    #expect(try await dao.getById(entryId: "damaged") == damaged)
  }

  @Test(arguments: [DownloadEntryStatus.PausedConnectivity, .Canceling, .Canceled])
  func lateFailureCannotReplaceUserOrConnectivityState(_ status: DownloadEntryStatus) async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [threeBookEntry(status: .Queued)])
    let source = TestRemoteItemDownloadDataSource { _ in
      try await store.updateStatus(entryId: "entry-1", status: status)
      throw DownloadError("late response")
    }
    let outcome = try await runner(store, source).runEntry(entryId: "entry-1")
    let paused = status == .PausedConnectivity
    #expect(outcome == (paused ? .Success : .Canceled))
    #expect(store.entries.first?.status == (paused ? .PausedConnectivity : .Canceled))
    #expect(store.entries.first?.errorMessage == nil)
    #expect(source.downloadedItemIds == ["book-1"])
  }

  @Test(arguments: [true, false])
  func successfulResponseAfterPauseOrRemovalStopsBatchAndEffects(_ pause: Bool) async throws {
    let store = DatabaseDownloadQueueStore(
      downloadQueueDao: DownloadQueueDao(database: try UnifiedReaderDatabaseFactory.inMemory()))
    try await store.putEntry(entry: threeBookEntry(status: .Queued))
    let effect = RecordingDownloadCompletionSideEffect()
    let source = TestRemoteItemDownloadDataSource { _ in
      if pause {
        try await store.updateStatus(entryId: "entry-1", status: .PausedConnectivity)
      } else {
        try await store.deleteEntry(entryId: "entry-1")
      }
    }
    _ = try await runner(store, source, effects: [effect]).runEntry(entryId: "entry-1")
    let entry = try await store.getEntry(entryId: "entry-1")
    #expect(entry?.status == (pause ? .PausedConnectivity : nil))
    #expect(entry?.currentItemId == nil)
    #expect(entry?.completedItemIds.isEmpty != false)
    #expect(effect.completedItemIds.isEmpty)
    #expect(source.downloadedItemIds == ["book-1"])
  }

  @Test func retryNeedsAFailedOrCanceledEntryAndCannotResetAnActiveWorker() async throws {
    let store = DatabaseDownloadQueueStore(
      downloadQueueDao: DownloadQueueDao(database: try UnifiedReaderDatabaseFactory.inMemory()))
    let scheduler = RecordingDownloadWorkScheduler()
    let source = TestRemoteItemDownloadDataSource()
    let queue = controller(store, source, scheduler)
    try await store.putEntry(entry: testEntry(status: .Failed))
    #expect(try await runner(store, source).runEntry(entryId: "entry-1") == .Failure)
    #expect(source.downloadedItemIds.isEmpty)
    try await queue.retry(entryId: "entry-1")
    try await queue.retry(entryId: "entry-1")
    #expect(scheduler.scheduledEntryIds == ["entry-1"])
    for status in [DownloadEntryStatus.Queued, .Running, .Canceling, .PausedConnectivity, .Completed] {
      let entry = testEntry(status: status)
      try await store.putEntry(entry: entry)
      #expect(try await !store.retryEntryIfNoOtherActiveTrackedItems(entryId: entry.id))
      #expect(try await store.getEntry(entryId: entry.id) == entry)
    }
  }

  @Test func removeDoesNotDeleteAFileSharedWithANewerEntry() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry("old", status: .Failed, items: ["a", "b"], done: ["a", "b"]),
      testEntry("new", status: .Completed, items: ["a"], done: ["a"], createdAt: 2),
    ])
    let source = TestRemoteItemDownloadDataSource(storedItemIds: ["a", "b"])
    let queue = controller(store, source)
    #expect(try await queue.remove(entryId: "old"))
    #expect(try await queue.resolveOpenItem(entryId: "new")?.id == "a")
    #expect(source.storedDocumentUri(item: testReadableItem("b")) == nil)
  }

  @Test func cancellationStillWinsWhenWorkerStopsBetweenReadAndWrite() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry(status: .Running)]) {
      id, count, store in
      if count == 1 { try await store.updateStatus(entryId: id, status: .Queued) }
    }
    try await controller(store).cancel(entryId: "entry-1")
    #expect(store.entries.first?.status == .Canceled)
  }

  @Test func restoredRunningJobCanBeCanceledBeforeItHasAWorker() async throws {
    let fixture = SchedulerFixture()
    defer { fixture.scope.cancel() }
    try await fixture.store.putEntry(entry: testEntry(status: .Running))
    let queue = controller(fixture.store, fixture.source, fixture.scheduler)
    try await queue.cancel(entryId: "entry-1")
    #expect(fixture.store.entries.first?.status == .Canceled)
  }

  @Test(arguments: [true, false])
  func retryOrReconnectDuringUnwindRunsOnceAfterPreviousAttempt(_ retry: Bool) async throws {
    let scope = TaskScope(), gate = TestGate(), started = TestGate()
    defer {
      gate.open()
      scope.cancel()
    }
    let first = Mutex(true)
    let source = TestRemoteItemDownloadDataSource { _ in
      let wait = first.withLock { value in
        defer { value = false }
        return value
      }
      if wait {
        started.open()
        // Model a transport that has received cancellation but has yet to acknowledge it.
        try await Task { try await gate.wait() }.value
        throw URLError(.cancelled)
      }
    }
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    let scheduler = TaskDownloadWorkScheduler(
      scope: scope, runner: runner(store, source), monitor: TestNetworkMonitor(true))
    let queue = controller(store, source, scheduler)
    _ = try await queue.ensureScheduled()
    try await waitUntil { started.state.value }
    _ = try await queue.ensureScheduled(canScheduleSource: { _ in false })
    #expect(store.entries.first?.status == .PausedConnectivity)
    if retry {
      try await queue.cancel(entryId: "entry-1")
      #expect(store.entries.first?.status == .Canceled)
      try await queue.retry(entryId: "entry-1")
    } else {
      _ = try await queue.ensureScheduled()
    }
    #expect(source.downloadedItemIds == ["book-1"])
    gate.open()
    try await waitUntil { scheduler.workToken(entryId: "entry-1") == nil }
    #expect(store.entries.first?.status == .Completed)
    #expect(source.downloadedItemIds == ["book-1", "book-1"])
  }
}
