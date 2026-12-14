import CoreModel
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

func testReadableItem(_ id: String, title: String? = nil) -> ReadableItem {
  ReadableItem(
    id: id, sourceType: .KAVITA, libraryId: "library", remoteId: id, title: title ?? id,
    format: .CBZ)
}
func testQueuedItem(_ id: String, title: String? = nil) -> QueuedDownloadItem {
  QueuedDownloadItem(
    id: id, sourceType: .KAVITA, libraryId: "library", remoteId: id, remoteFileId: nil,
    remoteFileType: nil, title: title ?? id, formatName: "CBZ", pageCount: nil)
}
func testEntry(
  _ id: String = "entry-1", status: DownloadEntryStatus = .Queued,
  items: [String] = ["book-1"], done: ModelStringSet = [], createdAt: Int64 = 1,
  completedAt: Int64? = nil
) -> DownloadEntry {
  DownloadEntry(
    id: id, selectedItemId: items.first ?? id, selectedItemTitle: items.first ?? id,
    sourceType: .KAVITA, actionItems: items.map { testQueuedItem($0) },
    trackedItemIds: ModelStringSet(items),
    completedItemIds: done, status: status, createdAtEpochMillis: createdAt,
    updatedAtEpochMillis: completedAt ?? createdAt, completedAtEpochMillis: completedAt)
}
func threeBookEntry(status: DownloadEntryStatus) -> DownloadEntry {
  testEntry(status: status, items: ["book-1", "book-2", "book-3"]).copy {
    $0.selectedItemTitle = "3 selected items"
  }
}

final class InMemoryDownloadQueueStore: DownloadQueueStore {
  let state: CurrentValueFlow<[DownloadEntry]>
  private let enqueueMutex = AsyncMutex()
  private let callCount = Mutex(0)
  private let onGetEntry:
    (@Sendable (String, Int, InMemoryDownloadQueueStore) async throws -> Void)?
  init(
    initialEntries: [DownloadEntry] = [],
    onGetEntry: (@Sendable (String, Int, InMemoryDownloadQueueStore) async throws -> Void)? = nil
  ) {
    state = CurrentValueFlow(initialEntries)
    self.onGetEntry = onGetEntry
  }
  var entries: [DownloadEntry] { state.value }
  func observeEntries() -> ModelFlow<DownloadEntriesSnapshot> {
    CurrentValueFlow(DownloadEntriesSnapshot(entries: state.value)).flow
  }
  func getEntries() async throws -> [DownloadEntry] { state.value }
  func getEntry(entryId: String) async throws -> DownloadEntry? {
    let entry = entries.first { textEquals($0.id, entryId) }
    let count = callCount.withLock {
      $0 += 1
      return $0
    }
    try await onGetEntry?(entryId, count, self)
    return entry
  }
  func putEntry(entry: DownloadEntry) async throws {
    state.update { $0 = $0.filter { !textEquals($0.id, entry.id) } + [entry] }
  }
  func putEntryIfNoActiveTrackedItems(entry: DownloadEntry) async throws -> Bool {
    try await enqueueMutex.withLock {
      if self.entries.hasActiveTrackedItemOverlap(
        trackedItemIds: entry.trackedItemIds, ignoredEntryId: nil)
      {
        return false
      }
      try await self.putEntry(entry: entry)
      return true
    }
  }
  func retryEntryIfNoOtherActiveTrackedItems(entryId: String) async throws -> Bool {
    try await enqueueMutex.withLock {
      guard let entry = self.entries.first(where: { textEquals($0.id, entryId) }) else {
        return false
      }
      if self.entries.hasActiveTrackedItemOverlap(
        trackedItemIds: entry.trackedItemIds, ignoredEntryId: entryId)
      {
        return false
      }
      self.state.update { entries in
        entries = entries.map { existing in
          guard textEquals(existing.id, entryId) else { return existing }
          return existing.copy {
            $0.status = .Queued
            $0.errorMessage = nil
            $0.currentItemId = nil
            $0.currentItemTitle = nil
            $0.completedAtEpochMillis = nil
          }
        }
      }
      return true
    }
  }
  func updateStatus(
    entryId: String, status: DownloadEntryStatus, currentItemId: String?, currentItemTitle: String?,
    errorMessage: String?, completedAtEpochMillis: Int64?
  ) async throws {
    state.update { entries in
      entries = entries.map { entry in
        guard textEquals(entry.id, entryId) else { return entry }
        return entry.copy {
          $0.status = status
          $0.currentItemId = currentItemId
          $0.currentItemTitle = currentItemTitle
          $0.errorMessage = errorMessage
          $0.completedAtEpochMillis = completedAtEpochMillis
        }
      }
    }
  }
  func updateStatusIfCurrentStatusIn(
    entryId: String, expectedStatuses: Set<DownloadEntryStatus>, status: DownloadEntryStatus,
    currentItemId: String?, currentItemTitle: String?, errorMessage: String?,
    completedAtEpochMillis: Int64?
  ) async throws -> Bool {
    var updated = false
    state.update { entries in
      entries = entries.map { entry in
        guard textEquals(entry.id, entryId), expectedStatuses.contains(entry.status) else {
          return entry
        }
        updated = true
        return entry.copy {
          $0.status = status
          $0.currentItemId = currentItemId
          $0.currentItemTitle = currentItemTitle
          $0.errorMessage = errorMessage
          $0.completedAtEpochMillis = completedAtEpochMillis
        }
      }
    }
    return updated
  }
  func updateProgress(
    entryId: String, completedItemIds: ModelStringSet, currentItemId: String?,
    currentItemTitle: String?
  ) async throws {
    state.update { entries in
      entries = entries.map { entry in
        guard textEquals(entry.id, entryId) else { return entry }
        return entry.copy {
          $0.completedItemIds = completedItemIds
          $0.currentItemId = currentItemId
          $0.currentItemTitle = currentItemTitle
        }
      }
    }
  }
  func deleteEntry(entryId: String) async throws -> Int {
    var removed = 0
    state.update { entries in
      let count = entries.count
      entries.removeAll { textEquals($0.id, entryId) }
      removed = count - entries.count
    }
    return removed
  }
}
final class RecordingDownloadWorkScheduler: DownloadWorkScheduler {
  private let scheduled = Mutex<[String]>([])
  private let canceled = Mutex<[String]>([])
  var scheduledEntryIds: [String] { scheduled.withLock { $0 } }
  var canceledEntryIds: [String] { canceled.withLock { $0 } }
  func scheduleEntry(entryId: String) { scheduled.withLock { $0.append(entryId) } }
  func cancelEntry(entryId: String) { canceled.withLock { $0.append(entryId) } }
}
final class TestRemoteItemDownloadDataSource: RemoteItemDownloadDataSource {
  let sourceType: SourceType
  private let stored: Mutex<ModelStringSet>
  private let downloaded = Mutex<[String]>([])
  let undeletableItemIds: ModelStringSet
  let onDownload: @Sendable (ReadableItem) async throws -> Void
  init(
    storedItemIds: ModelStringSet = [], undeletableItemIds: ModelStringSet = [],
    sourceType: SourceType = .KAVITA,
    onDownload: @escaping @Sendable (ReadableItem) async throws -> Void = { _ in }
  ) {
    stored = Mutex(storedItemIds)
    self.undeletableItemIds = undeletableItemIds
    self.sourceType = sourceType
    self.onDownload = onDownload
  }
  var downloadedItemIds: [String] { downloaded.withLock { $0 } }
  func storedDocumentUri(item: ReadableItem) -> URL? {
    stored.withLock { $0.contains(item.id) ? URL(fileURLWithPath: "/" + item.id) : nil }
  }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    downloaded.withLock { $0.append(item.id) }
    _ = stored.withLock { $0.insert(item.id) }
    try await onDownload(item)
    return URL(fileURLWithPath: "/" + item.id)
  }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet { [] }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    if undeletableItemIds.contains(item.id) { return false }
    return stored.withLock {
      let existed = $0.contains(item.id)
      $0.remove(item.id)
      return existed
    }
  }
}
final class RecordingDownloadCompletionSideEffect: DownloadCompletionSideEffect {
  let state = Mutex<[String]>([])
  var completedItemIds: [String] { state.withLock { $0 } }
  func supports(item: ReadableItem) -> Bool { true }
  func onDownloadCompleted(item: ReadableItem) async throws {
    state.withLock { $0.append(item.id) }
  }
}
struct FailingDownloadCompletionSideEffect: DownloadCompletionSideEffect {
  func supports(item: ReadableItem) -> Bool { true }
  func onDownloadCompleted(item: ReadableItem) async throws { throw DownloadError("sync failed") }
}
struct CancelingDownloadCompletionSideEffect: DownloadCompletionSideEffect {
  func supports(item: ReadableItem) -> Bool { true }
  func onDownloadCompleted(item: ReadableItem) async throws { throw CancellationError() }
}
func controller(
  _ store: any DownloadQueueStore,
  _ source: any RemoteItemDownloadDataSource = TestRemoteItemDownloadDataSource(),
  _ scheduler: any DownloadWorkScheduler = RecordingDownloadWorkScheduler()
) -> RemoteDownloadQueueController {
  RemoteDownloadQueueController(
    store: store, scheduler: scheduler, remoteDownloadDataSources: [source])
}
func runner(
  _ store: any DownloadQueueStore,
  _ source: any RemoteItemDownloadDataSource = TestRemoteItemDownloadDataSource(),
  effects: [any DownloadCompletionSideEffect] = [],
  canRun: @escaping @Sendable (SourceType) -> Bool = { _ in true }
) -> RemoteDownloadWorkerRunner {
  RemoteDownloadWorkerRunner(
    store: store, remoteDownloadDataSources: [source], completionSideEffects: effects,
    canRunSource: canRun)
}

final class TestGate: Sendable {
  let state = CurrentValueFlow(false)
  func open() { state.set(true) }
  func wait() async throws {
    for try await value in state {
      try Task.checkCancellation()
      if value { return }
    }
    try Task.checkCancellation()
  }
}
func waitUntil(_ predicate: @escaping @Sendable () -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !predicate() && ContinuousClock.now < deadline {
    try await Task.sleep(for: .milliseconds(1))
  }
  try #require(predicate(), "Timed out waiting for asynchronous work")
}
