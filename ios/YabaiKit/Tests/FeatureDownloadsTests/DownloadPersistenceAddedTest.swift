import CoreDatabase
import CoreModel
import Foundation
import Testing

@testable import FeatureDownloads

struct DownloadPersistenceAddedTest {
  @Test func added_databaseStoreOperationsAndObservation() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let store = DatabaseDownloadQueueStore(
      downloadQueueDao: DownloadQueueDao(database: database), timeProvider: { 40 })
    var entry = testEntry()
    try await store.putEntry(entry: entry)
    #expect(try await store.getEntry(entryId: entry.id) == entry)
    #expect(try await store.getEntries() == [entry])
    var iterator = store.observeEntries().makeAsyncIterator()
    #expect(try await iterator.next()?.entries == [entry])
    #expect(
      try await !store.updateStatusIfCurrentStatusIn(
        entryId: entry.id, expectedStatuses: [.Failed], status: .Running))
    #expect(try await store.getEntry(entryId: entry.id) == entry)
    #expect(
      try await !store.putEntryIfNoActiveTrackedItems(entry: entry.copy { $0.id = "overlap" }))
    let failed = testEntry("failed", status: .Failed)
    try await store.putEntry(entry: failed)
    #expect(try await !store.retryEntryIfNoOtherActiveTrackedItems(entryId: failed.id))
    #expect(try await store.getEntry(entryId: failed.id)?.status == .Failed)
    #expect(
      try await store.updateStatusIfCurrentStatusIn(
        entryId: entry.id, expectedStatuses: [.Queued], status: .Completed,
        completedAtEpochMillis: 39))
    #expect(try await store.getEntry(entryId: entry.id)?.updatedAtEpochMillis == 40)
    #expect(try await store.retryEntryIfNoOtherActiveTrackedItems(entryId: failed.id))
    #expect(try await store.getEntry(entryId: failed.id)?.status == .Queued)
    try await store.updateProgress(
      entryId: failed.id, completedItemIds: ["book-1"], currentItemId: "book-1",
      currentItemTitle: "Title")
    #expect(try await store.getEntry(entryId: failed.id)?.completedItemIds == ["book-1"])
    #expect(try await store.deleteEntry(entryId: entry.id) == 1)
    #expect(try await store.deleteEntry(entryId: entry.id) == 0)
    #expect(try await store.getEntry(entryId: entry.id) == nil)
    #expect(try await !store.retryEntryIfNoOtherActiveTrackedItems(entryId: "missing"))
    entry.id = "new"
    entry.trackedItemIds = ["other"]
    #expect(try await store.putEntryIfNoActiveTrackedItems(entry: entry))
  }
  @Test func added_mapperRoundTripPreservesDelimitersUnicodeAndOrder() throws {
    let ids = ["b,1\nКнига", "a|2\n日本語"]
    let entry = testEntry("очередь", items: ids, done: ModelStringSet(ids.reversed())).copy {
      $0.selectedItemTitle = "Title,\n日本語"
      $0.actionItems = $0.actionItems.map { item in
        item.copy {
          $0.title = "Book,\nКнига"
          $0.coverUrl = "https://a/b,c"
          $0.comicSeries = "Серия"
          $0.comicIssueTitle = "号"
          $0.comicVolume = "1"
          $0.comicIssueNumber = "2"
          $0.pageCount = 100
          $0.remoteFileId = "f,\n1"
          $0.remoteFileType = "CBZ"
        }
      }
    }
    let result = try #require(try entry.toEntity().toDomainOrNull())
    #expect(result == entry)
    #expect(Array(result.trackedItemIds) == ids)
    #expect(Array(result.completedItemIds) == ids.reversed())
  }
  @Test func added_mapperExactStoredTextAndLegacyNineFields() throws {
    let entry = testEntry("e", items: ["a"], done: ["a"])
    let entity = entry.toEntity()
    #expect(entity.actionItemsEncoded == "YQ|S0FWSVRB|bGlicmFyeQ|YQ|||YQ|Q0Ja||||||")
    #expect(entity.trackedItemIdsEncoded == "YQ")
    #expect(entity.completedItemIdsEncoded == "YQ")
    #expect(entity.sourceType == "KAVITA")
    #expect(entity.status == "Queued")
    #expect(
      try entity.copy { $0.actionItemsEncoded = "YQ|S0FWSVRB|bGlicmFyeQ|YQ|||YQ|Q0Ja|" }
        .toDomainOrNull()
        == entry)
  }
  @Test func added_mapperRejectsUnknownNamesAndInvalidNumbers() throws {
    let entity = testEntry().toEntity()
    #expect(try entity.copy { $0.sourceType = "UNKNOWN" }.toDomainOrNull() == nil)
    #expect(throws: DownloadError.self) {
      try entity.copy { $0.status = "Unknown" }.toDomainOrNull()
    }
    #expect(throws: DownloadError.self) {
      try entity.copy {
        $0.actionItemsEncoded = "YQ|S0FWSVRB|bGlicmFyeQ|YQ|||YQ|Q0Ja|MjE0NzQ4MzY0OA"
      }.toDomainOrNull()
    }
    #expect(throws: DownloadError.self) {
      try entity.copy { $0.actionItemsEncoded = "YQ|" }.toDomainOrNull()
    }
    #expect(throws: DownloadError.self) {
      try testQueuedItem("a").copy { $0.formatName = "invalid" }.toReadableItem()
    }
  }
  @Test func added_databaseCancellationSettlementIsNonCancellable() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let store = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: database))
    try await store.putEntry(entry: testEntry())
    let started = CurrentValueFlow(false)
    let source = TestRemoteItemDownloadDataSource { _ in
      started.set(true)
      try await Task.sleep(for: .seconds(60))
    }
    let task = Task { try await runner(store, source).runEntry(entryId: "entry-1") }
    try await waitUntil { started.value }
    try await store.updateStatus(entryId: "entry-1", status: .Canceling)
    task.cancel()
    #expect(try await task.value == .Canceled)
    #expect(try await store.getEntry(entryId: "entry-1")?.status == .Canceled)
  }
}
