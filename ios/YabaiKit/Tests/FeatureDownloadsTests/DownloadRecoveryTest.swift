import CoreDatabase
import Foundation
import Testing

@testable import FeatureDownloads

struct DownloadRecoveryTest {
  @Test func interruptedBatchSurvivesReopeningOfflineAndOnlyResumesMissingFiles() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("queue.sqlite")
    let entry = threeBookEntry(status: .Queued)
    let scheduler = RecordingDownloadWorkScheduler()
    do {
      let db = try UnifiedReaderDatabaseFactory.create(at: url)
      let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: db))
      try await store.putEntry(entry: entry)
      let source = TestRemoteItemDownloadDataSource { item in
        if item.id == "book-2" { throw CancellationError() }
      }
      #expect(try await runner(store, source).runEntry(entryId: entry.id) == .Stopped)
      try db.close()
    }
    do {
      let db = try UnifiedReaderDatabaseFactory.create(at: url)
      let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: db))
      let queue = controller(store, TestRemoteItemDownloadDataSource(), scheduler)
      #expect(try await queue.ensureScheduled { _ in false } == 0)
      #expect(try await store.getEntry(entryId: entry.id)?.status == .PausedConnectivity)
      try db.close()
    }
    let db = try UnifiedReaderDatabaseFactory.create(at: url)
    let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: db))
    let source = TestRemoteItemDownloadDataSource(storedItemIds: ["book-1"])
    let queue = controller(store, source, scheduler)
    #expect(try await queue.ensureScheduled() == 1)
    #expect(scheduler.scheduledEntryIds == [entry.id])
    #expect(try await runner(store, source).runEntry(entryId: entry.id) == .Success)
    #expect(source.downloadedItemIds == ["book-2", "book-3"])
    let saved = try #require(try await store.getEntry(entryId: entry.id))
    #expect(saved.status == .Completed)
    #expect(saved.completedItemIds == entry.trackedItemIds)
    try db.close()
  }

  @Test func providerWrappingSystemStopInNetworkErrorLeavesWorkQueued() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: db))
    let entry = threeBookEntry(status: .Queued)
    try await store.putEntry(entry: entry)
    let source = TestRemoteItemDownloadDataSource { item in
      if item.id == "book-2" {
        withUnsafeCurrentTask { $0?.cancel() }
        throw URLError(.networkConnectionLost)
      }
    }
    let worker = runner(store, source)
    let outcome = try await Task { try await worker.runEntry(entryId: entry.id) }.value
    #expect(outcome == .Stopped)
    let saved = try #require(try await store.getEntry(entryId: entry.id))
    #expect(saved.status == .Queued)
    #expect(saved.completedItemIds == ["book-1"])
    #expect(saved.errorMessage == nil)
    try db.close()
  }

  @Test func offlinePauseStopsProgressWritesAndPreventsStartingTheNextFile() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [threeBookEntry(status: .Queued)])
    let source = TestRemoteItemDownloadDataSource { _ in
      try await store.updateStatus(entryId: "entry-1", status: .PausedConnectivity)
    }
    #expect(try await runner(store, source).runEntry(entryId: "entry-1") == .Success)
    #expect(source.downloadedItemIds == ["book-1"])
    #expect(store.entries.first?.completedItemIds.isEmpty == true)
    #expect(store.entries.first?.currentItemId == nil)
    #expect(store.entries.first?.status == .PausedConnectivity)
  }

  @Test func lateReadErrorPreservesCancellation() async throws {
    try await lateFailure(.Canceling, expected: .Canceled)
  }

  @Test func lateReadErrorPreservesOfflinePause() async throws {
    try await lateFailure(.PausedConnectivity, expected: .PausedConnectivity)
  }

  @Test func ordinaryFailureRemainsRetryable() async throws {
    try await lateFailure(.Running, expected: .Failed)
  }

  private func lateFailure(_ interruption: DownloadEntryStatus, expected: DownloadEntryStatus) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: db))
    let entry = threeBookEntry(status: .Queued)
    try await store.putEntry(entry: entry)
    let source = TestRemoteItemDownloadDataSource { item in
      if item.id == "book-2" {
        try await store.updateStatus(entryId: entry.id, status: interruption)
        throw DownloadError("Disconnected")
      }
    }
    let outcome = try await runner(store, source).runEntry(entryId: entry.id)
    let saved = try #require(try await store.getEntry(entryId: entry.id))
    #expect(saved.status == expected)
    #expect(saved.completedItemIds == ["book-1"])
    if expected == .Failed {
      #expect(outcome == .Failure)
      #expect(saved.errorMessage == "Disconnected")
    } else {
      #expect(saved.errorMessage == nil)
      if expected == .Canceled { #expect(outcome == .Canceled) }
    }
  }
}
