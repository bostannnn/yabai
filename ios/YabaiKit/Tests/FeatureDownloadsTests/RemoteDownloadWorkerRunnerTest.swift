import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct RemoteDownloadWorkerRunnerTest {
  @Test("run entry marks download completed and triggers side effects")
  func run_entry_marks_download_completed_and_triggers_side_effects() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    let source = TestRemoteItemDownloadDataSource()
    let effect = RecordingDownloadCompletionSideEffect()
    #expect(
      try await runner(store, source, effects: [effect]).runEntry(entryId: "entry-1") == .Success)
    #expect(store.entries.first?.status == .Completed)
    #expect(store.entries.first?.completedItemIds == ["book-1"])
    #expect(source.downloadedItemIds == ["book-1"])
    #expect(effect.completedItemIds == ["book-1"])
  }

  @Test("run entry pauses running download when source cannot run")
  func run_entry_pauses_running_download_when_source_cannot_run() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry(status: .Running).copy {
        $0.currentItemId = "book-1"
        $0.currentItemTitle = "book-1"
      }
    ])
    let source = TestRemoteItemDownloadDataSource()
    #expect(
      try await runner(store, source, canRun: { _ in false }).runEntry(entryId: "entry-1")
        == .Success)
    #expect(store.entries.first?.status == .PausedConnectivity)
    #expect(store.entries.first?.currentItemId == "book-1")
    #expect(source.downloadedItemIds.isEmpty)
  }

  @Test("run entry stays completed when side effect fails after local download")
  func run_entry_stays_completed_when_side_effect_fails_after_local_download() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    let source = TestRemoteItemDownloadDataSource()
    #expect(
      try await runner(store, source, effects: [FailingDownloadCompletionSideEffect()]).runEntry(
        entryId: "entry-1") == .Success)
    #expect(store.entries.first?.status == .Completed)
    #expect(store.entries.first?.completedItemIds == ["book-1"])
    #expect(source.downloadedItemIds == ["book-1"])
  }

  @Test("run entry queues the download again when stopped during a side effect")
  func run_entry_queues_the_download_again_when_stopped_during_a_side_effect() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    #expect(
      try await runner(store, effects: [CancelingDownloadCompletionSideEffect()]).runEntry(
        entryId: "entry-1") == .Stopped)
    #expect(store.entries.first?.status == .Queued)
    #expect(store.entries.first?.completedItemIds == ["book-1"])
  }

  @Test("run entry queues a download stopped by the system and the rerun resumes it")
  func run_entry_queues_a_download_stopped_by_the_system_and_the_rerun_resumes_it() async throws {
    let stop = Mutex<String?>("book-2")
    let source = TestRemoteItemDownloadDataSource { item in
      let shouldStop = stop.withLock { value in
        if value == item.id {
          value = nil
          return true
        }
        return false
      }
      if shouldStop { throw CancellationError() }
    }
    let store = InMemoryDownloadQueueStore(initialEntries: [threeBookEntry(status: .Queued)])
    let sut = runner(store, source)
    #expect(try await sut.runEntry(entryId: "entry-1") == .Stopped)
    #expect(store.entries.first?.status == .Queued)
    #expect(store.entries.first?.completedItemIds == ["book-1"])
    #expect(try await sut.runEntry(entryId: "entry-1") == .Success)
    #expect(store.entries.first?.status == .Completed)
    #expect(store.entries.first?.completedItemIds == ["book-1", "book-2", "book-3"])
    #expect(source.downloadedItemIds == ["book-1", "book-2", "book-2", "book-3"])
  }

  @Test("run entry records a user cancel that stops the work as canceled")
  func run_entry_records_a_user_cancel_that_stops_the_work_as_canceled() async throws {
    let holder = Mutex<RemoteDownloadQueueController?>(nil)
    let scheduler = RecordingDownloadWorkScheduler()
    let source = TestRemoteItemDownloadDataSource { item in
      if item.id == "book-2" {
        let sut = holder.withLock { $0 }
        try await sut?.cancel(entryId: "entry-1")
        throw CancellationError()
      }
    }
    let store = InMemoryDownloadQueueStore(initialEntries: [threeBookEntry(status: .Queued)])
    holder.withLock { $0 = controller(store, source, scheduler) }
    let sut = runner(store, source)
    #expect(try await sut.runEntry(entryId: "entry-1") == .Canceled)
    #expect(store.entries.first?.status == .Canceled)
    #expect(store.entries.first?.completedItemIds == ["book-1"])
    #expect(try await sut.runEntry(entryId: "entry-1") == .Success)
    #expect(store.entries.first?.status == .Canceled)
  }

  @Test("run entry honors cancel persisted after load and before running")
  func run_entry_honors_cancel_persisted_after_load_and_before_running() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()]) { id, count, store in
      if id == "entry-1" && count == 1 {
        try await store.updateStatus(entryId: id, status: .Canceled, completedAtEpochMillis: 2)
      }
    }
    let source = TestRemoteItemDownloadDataSource()
    #expect(try await runner(store, source).runEntry(entryId: "entry-1") == .Canceled)
    #expect(store.entries.first?.status == .Canceled)
    #expect(source.downloadedItemIds.isEmpty)
  }

  @Test("run entry does not overwrite canceled status with completed")
  func run_entry_does_not_overwrite_canceled_status_with_completed() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    let source = TestRemoteItemDownloadDataSource { item in
      if item.id == "book-1" {
        try await store.updateStatus(
          entryId: "entry-1", status: .Canceled, completedAtEpochMillis: 2)
      }
    }
    #expect(try await runner(store, source).runEntry(entryId: "entry-1") == .Canceled)
    #expect(store.entries.first?.status == .Canceled)
    #expect(store.entries.first?.completedItemIds == ["book-1"])
  }

  @Test("run entry finalizes canceling entry as canceled")
  func run_entry_finalizes_canceling_entry_as_canceled() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry(status: .Canceling)])
    #expect(try await runner(store).runEntry(entryId: "entry-1") == .Canceled)
    #expect(store.entries.first?.status == .Canceled)
  }

  @Test("clear completed keeps canceling entries until cancellation is finalized")
  func clear_completed_keeps_canceling_entries_until_cancellation_is_finalized() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry("canceling-entry", status: .Canceling),
      testEntry(
        "completed-entry", status: .Completed, items: ["book-2"], done: ["book-2"], completedAt: 2),
    ])
    #expect(try await controller(store).clearCompleted() == 1)
    #expect(store.entries.map(\.id) == ["canceling-entry"])
    #expect(store.entries.first?.status == .Canceling)
  }

  @Test("clear completed keeps the files of a partially completed canceled entry")
  func clear_completed_keeps_the_files_of_a_partially_completed_canceled_entry() async throws {
    let source = TestRemoteItemDownloadDataSource(storedItemIds: ["book-1"])
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry(status: .Canceled, items: ["book-1", "book-2"], done: ["book-1"], completedAt: 2)
    ])
    #expect(try await controller(store, source).clearCompleted() == 1)
    #expect(store.entries.isEmpty)
    #expect(source.storedDocumentUri(item: testReadableItem("book-1")) != nil)
  }

  @Test("resolve open item returns null when completed files are missing locally")
  func resolve_open_item_returns_null_when_completed_files_are_missing_locally() async throws {
    let entry = testEntry(status: .Completed, items: ["chapter-1"], done: ["chapter-1"]).copy {
      $0.selectedItemId = "series-1"
      $0.selectedItemTitle = "Series"
      $0.trackedItemIds.insert("series-1")
    }
    let store = InMemoryDownloadQueueStore(initialEntries: [entry])
    #expect(try await controller(store).resolveOpenItem(entryId: "entry-1") == nil)
  }

}
