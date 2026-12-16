import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct RemoteDownloadQueueControllerTest {
  @Test("An offline download waits for its server and resumes on reconnect")
  func offlineEnqueue() async throws {
    let store = InMemoryDownloadQueueStore()
    let scheduler = RecordingDownloadWorkScheduler()
    let item = testReadableItem("book-1")
    let queue = controller(store, TestRemoteItemDownloadDataSource(), scheduler)
    let result = try await queue.enqueue(item: item, items: [item], canScheduleSource: { _ in false })
    #expect(store.entries.first?.status == .PausedConnectivity)
    #expect(result.message == "Waiting for Kavita")
    #expect(scheduler.scheduledEntryIds.isEmpty)
    #expect(try await queue.ensureScheduled() == 1)
    #expect(scheduler.scheduledEntryIds == store.entries.map(\.id))
  }

  @Test("enqueue stores queued entry and schedules work")
  func enqueue_stores_queued_entry_and_schedules_work() async throws {
    let store = InMemoryDownloadQueueStore()
    let scheduler = RecordingDownloadWorkScheduler()
    let item = testReadableItem("book-1")
    let result = try await controller(store, TestRemoteItemDownloadDataSource(), scheduler).enqueue(
      item: item, items: [item])
    #expect(!result.isError)
    #expect(result.message == "Downloading book-1")
    #expect(result.outcome == .Queued)
    #expect(store.entries.count == 1)
    #expect(result.entryId == store.entries.first?.id)
    #expect(store.entries.first?.status == .Queued)
    #expect(scheduler.scheduledEntryIds == store.entries.map(\.id))
  }

  @Test("enqueueBatch stores selected files in one queued entry")
  func enqueueBatch_stores_selected_files_in_one_queued_entry() async throws {
    let store = InMemoryDownloadQueueStore()
    let scheduler = RecordingDownloadWorkScheduler()
    let items = [testReadableItem("book-1"), testReadableItem("book-2")]
    let result = try await controller(store, TestRemoteItemDownloadDataSource(), scheduler)
      .enqueueBatch(selectedItems: items, allItems: items)
    let entry = try #require(store.entries.first)
    #expect(store.entries.count == 1)
    #expect(!result.isError)
    #expect(result.message == "Downloading 2 files")
    #expect(entry.selectedItemTitle == "2 selected items")
    #expect(entry.actionItemIds == ["book-1", "book-2"])
    #expect(entry.trackedItemIds == ["book-1", "book-2"])
    #expect(scheduler.scheduledEntryIds == [entry.id])
  }

  @Test("enqueue rejects overlapping active entries")
  func enqueue_rejects_overlapping_active_entries() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry(status: .Running)])
    let item = testReadableItem("book-1")
    let result = try await controller(store).enqueue(item: item, items: [item])
    #expect(result.isError)
    #expect(store.entries.count == 1)
  }

  @Test("enqueue rejects overlapping canceling entries")
  func enqueue_rejects_overlapping_canceling_entries() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry(status: .Canceling)])
    let item = testReadableItem("book-1")
    let result = try await controller(store).enqueue(item: item, items: [item])
    #expect(result.isError)
    #expect(store.entries.count == 1)
  }

  @Test("enqueue uses atomic overlap guard in store")
  func enqueue_uses_atomic_overlap_guard_in_store() async throws {
    let store = InMemoryDownloadQueueStore()
    let sut = controller(store)
    let item = testReadableItem("book-1")
    let first = try await sut.enqueue(item: item, items: [item])
    let second = try await sut.enqueue(item: item, items: [item])
    #expect(!first.isError)
    #expect(second.isError)
    #expect(second.outcome == .AlreadyQueued)
    #expect(second.message == "book-1 is already downloading")
    #expect(store.entries.count == 1)
  }

  @Test("cancel marks running entry as canceling until worker stops")
  func cancel_marks_running_entry_as_canceling_until_worker_stops() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry(status: .Running)])
    let scheduler = RecordingDownloadWorkScheduler()
    try await controller(store, TestRemoteItemDownloadDataSource(), scheduler).cancel(
      entryId: "entry-1")
    #expect(store.entries.first?.status == .Canceling)
    #expect(scheduler.canceledEntryIds == ["entry-1"])
  }

  @Test("remove deletes failed entry")
  func remove_deletes_failed_entry() async throws {
    let source = TestRemoteItemDownloadDataSource(storedItemIds: ["book-1"])
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry(status: .Failed, done: ["book-1"]).copy { $0.errorMessage = "Disk full" }
    ])
    #expect(try await controller(store, source).remove(entryId: "entry-1"))
    #expect(store.entries.isEmpty)
    #expect(source.storedDocumentUri(item: testReadableItem("book-1")) == nil)
  }

  @Test("remove keeps failed entry when stored file cannot be deleted")
  func remove_keeps_failed_entry_when_stored_file_cannot_be_deleted() async throws {
    let source = TestRemoteItemDownloadDataSource(
      storedItemIds: ["book-1", "book-2"], undeletableItemIds: ["book-2"])
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry(status: .Failed, items: ["book-1", "book-2"], done: ["book-1", "book-2"]).copy {
        $0.errorMessage = "Disk full"
      }
    ])
    let sut = controller(store, source)
    #expect(try await !sut.remove(entryId: "entry-1"))
    #expect(store.entries.map(\.id) == ["entry-1"])
    #expect(store.entries.first?.completedItemIds == ["book-2"])
    #expect(source.storedDocumentUri(item: testReadableItem("book-1")) == nil)
    #expect(
      source.storedDocumentUri(item: testReadableItem("book-2")) == URL(fileURLWithPath: "/book-2"))
  }

  @Test("retry after partial cleanup re-downloads removed files")
  func retry_after_partial_cleanup_re_downloads_removed_files() async throws {
    let source = TestRemoteItemDownloadDataSource(
      storedItemIds: ["book-1", "book-2"], undeletableItemIds: ["book-2"])
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry(status: .Failed, items: ["book-1", "book-2"], done: ["book-1", "book-2"]).copy {
        $0.errorMessage = "Disk full"
      }
    ])
    let sut = controller(store, source)
    #expect(try await !sut.remove(entryId: "entry-1"))
    try await sut.retry(entryId: "entry-1")
    #expect(try await runner(store, source).runEntry(entryId: "entry-1") == .Success)
    #expect(store.entries.first?.status == .Completed)
    #expect(store.entries.first?.completedItemIds == ["book-1", "book-2"])
    #expect(source.downloadedItemIds == ["book-1"])
  }

  @Test("retry does not requeue overlapping entry while another active entry exists")
  func retry_does_not_requeue_overlapping_entry_while_another_active_entry_exists() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry("failed-entry", status: .Failed).copy { $0.errorMessage = "boom" },
      testEntry("running-entry", status: .Running, createdAt: 2),
    ])
    let scheduler = RecordingDownloadWorkScheduler()
    try await controller(store, TestRemoteItemDownloadDataSource(), scheduler).retry(
      entryId: "failed-entry")
    #expect(store.entries.first { $0.id == "failed-entry" }?.status == .Failed)
    #expect(scheduler.scheduledEntryIds.isEmpty)
  }

  @Test("retry does not requeue overlapping entry while another canceling entry exists")
  func retry_does_not_requeue_overlapping_entry_while_another_canceling_entry_exists() async throws
  {
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry("failed-entry", status: .Failed).copy { $0.errorMessage = "boom" },
      testEntry("canceling-entry", status: .Canceling, createdAt: 2),
    ])
    let scheduler = RecordingDownloadWorkScheduler()
    try await controller(store, TestRemoteItemDownloadDataSource(), scheduler).retry(
      entryId: "failed-entry")
    #expect(store.entries.first { $0.id == "failed-entry" }?.status == .Failed)
    #expect(scheduler.scheduledEntryIds.isEmpty)
  }

  @Test("remove ignores active entry")
  func remove_ignores_active_entry() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry(status: .Running)])
    #expect(try await !controller(store).remove(entryId: "entry-1"))
    #expect(store.entries.map(\.id) == ["entry-1"])
  }

  @Test("resolve open item returns completed stored item")
  func resolve_open_item_returns_completed_stored_item() async throws {
    let entry = testEntry(
      status: .Completed, items: ["chapter-1", "chapter-2"], done: ["chapter-1", "chapter-2"]
    ).copy {
      $0.selectedItemId = "series-1"
      $0.selectedItemTitle = "Series"
      $0.trackedItemIds.insert("series-1")
    }
    let store = InMemoryDownloadQueueStore(initialEntries: [entry])
    let source = TestRemoteItemDownloadDataSource(storedItemIds: ["chapter-1", "chapter-2"])
    #expect(
      try await controller(store, source).resolveOpenItem(entryId: "entry-1")?.id == "chapter-1")
  }

  @Test("ensure scheduled finalizes canceling entries and only schedules queued work")
  func ensure_scheduled_finalizes_canceling_entries_and_only_schedules_queued_work() async throws {
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry("canceling-entry", status: .Canceling),
      testEntry("queued-entry", items: ["book-2"]),
    ])
    let scheduler = RecordingDownloadWorkScheduler()
    #expect(
      try await controller(store, TestRemoteItemDownloadDataSource(), scheduler).ensureScheduled()
        == 1)
    #expect(scheduler.scheduledEntryIds == ["queued-entry"])
    #expect(store.entries.first?.status == .Canceled)
  }

  @Test("ensure scheduled pauses queued and running entries while source cannot be scheduled")
  func ensure_scheduled_pauses_queued_and_running_entries_while_source_cannot_be_scheduled()
    async throws
  {
    let store = InMemoryDownloadQueueStore(initialEntries: [
      testEntry("queued-entry"),
      testEntry("running-entry", status: .Running, items: ["book-2"]).copy {
        $0.currentItemId = "book-2"
        $0.currentItemTitle = "book-2"
      },
    ])
    let scheduler = RecordingDownloadWorkScheduler()
    #expect(
      try await controller(store, TestRemoteItemDownloadDataSource(), scheduler).ensureScheduled(
        canScheduleSource: { _ in false }) == 0)
    #expect(scheduler.scheduledEntryIds.isEmpty)
    #expect(store.entries.map(\.status) == [.PausedConnectivity, .PausedConnectivity])
    #expect(store.entries.last?.currentItemId == "book-2")
  }

}
