import Testing
import AppGrimmory
import CoreCommon
import CoreModel
import FeatureDownloads
import Foundation
import Synchronization

final class TestDownloadQueueStore: DownloadQueueStore {
  private let snapshots: CurrentValueFlow<DownloadEntriesSnapshot>
  private let attempts = CurrentValueFlow(0)
  var enqueueAttempts: Int { attempts.value }
  init(initialEntries: [DownloadEntry] = []) {
    snapshots = .init(.init(entries: initialEntries))
  }
  var entries: [DownloadEntry] { snapshots.value.entries }
  func observeEntries() -> ModelFlow<DownloadEntriesSnapshot> { snapshots.flow }
  func getEntries() async throws -> [DownloadEntry] { entries }
  func getEntry(entryId: String) async throws -> DownloadEntry? {
    entries.first { textEquals($0.id, entryId) }
  }
  private func put(_ entry: DownloadEntry, in snapshot: inout DownloadEntriesSnapshot) {
    snapshot.entries.removeAll { textEquals($0.id, entry.id) }
    snapshot.entries.append(entry)
  }
  func putEntry(entry: DownloadEntry) async throws { snapshots.update { put(entry, in: &$0) } }

  private func overlaps(_ entries: [DownloadEntry], _ entry: DownloadEntry, retry: Bool) -> Bool {
    entries.contains { existing in
      if retry && textEquals(existing.id, entry.id) { return false }
      switch existing.status {
      case .Queued, .PausedConnectivity, .Running, .Canceling:
        return existing.trackedItemIds.contains { entry.trackedItemIds.contains($0) }
      default: return false
      }
    }
  }

  func putEntryIfNoActiveTrackedItems(entry: DownloadEntry) async throws -> Bool {
    var accepted = false
    snapshots.update { snapshot in
      guard !overlaps(snapshot.entries, entry, retry: false) else { return }
      put(entry, in: &snapshot)
      accepted = true
    }
    attempts.update { $0 += 1 }
    return accepted
  }
  func retryEntryIfNoOtherActiveTrackedItems(entryId: String) async throws -> Bool {
    var accepted = false
    snapshots.update { snapshot in
      guard var entry = snapshot.entries.first(where: { textEquals($0.id, entryId) }),
            !overlaps(snapshot.entries, entry, retry: true) else { return }
      entry.status = .Queued
      entry.errorMessage = nil
      entry.currentItemId = nil
      entry.currentItemTitle = nil
      entry.completedAtEpochMillis = nil
      put(entry, in: &snapshot)
      accepted = true
    }
    return accepted
  }
  func updateStatus(
    entryId: String, status: DownloadEntryStatus, currentItemId: String?, currentItemTitle: String?,
    errorMessage: String?, completedAtEpochMillis: Int64?
  ) async throws {
    _ = try await updateStatusIfCurrentStatusIn(
      entryId: entryId, expectedStatuses: Set(DownloadEntryStatus.allCases), status: status,
      currentItemId: currentItemId, currentItemTitle: currentItemTitle, errorMessage: errorMessage,
      completedAtEpochMillis: completedAtEpochMillis)
  }
  func updateStatusIfCurrentStatusIn(
    entryId: String, expectedStatuses: Set<DownloadEntryStatus>, status: DownloadEntryStatus,
    currentItemId: String?, currentItemTitle: String?, errorMessage: String?, completedAtEpochMillis: Int64?
  ) async throws -> Bool {
    var updated = false
    snapshots.update { snapshot in
      snapshot.entries = snapshot.entries.map { entry in
        guard textEquals(entry.id, entryId), expectedStatuses.contains(entry.status) else { return entry }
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
    entryId: String, completedItemIds: ModelStringSet, currentItemId: String?, currentItemTitle: String?
  ) async throws {
    snapshots.update { snapshot in
      snapshot.entries = snapshot.entries.map { entry in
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
    snapshots.update { snapshot in
      let previous = snapshot.entries.count
      snapshot.entries.removeAll { textEquals($0.id, entryId) }
      removed = previous - snapshot.entries.count
    }
    return removed
  }
}

final class ImmediateDownloadWorkScheduler: DownloadWorkScheduler {
  private struct Job: Sendable {
    let generation: UUID
    let task: Task<Void, Error>
  }
  private let jobs = Mutex<[[UInt16]: Job]>([:])
  private let scope: TaskScope
  private let runner: RemoteDownloadWorkerRunner
  init(scope: TaskScope, runner: RemoteDownloadWorkerRunner) {
    self.scope = scope
    self.runner = runner
  }
  func scheduleEntry(entryId: String) {
    let key = textKey(entryId)
    let generation = UUID()
    let old = jobs.withLock { jobs in
      let task = scope.launch { [weak self, runner] in
        defer { self?.finish(key, generation) }
        _ = try await runner.runEntry(entryId: entryId)
      }
      return jobs.updateValue(Job(generation: generation, task: task), forKey: key)
    }
    old?.task.cancel()
  }
  private func finish(_ key: [UInt16], _ generation: UUID) {
    jobs.withLock { jobs in
      if jobs[key]?.generation == generation { jobs[key] = nil }
    }
  }
  func cancelEntry(entryId: String) {
    let old = jobs.withLock { $0.removeValue(forKey: textKey(entryId)) }
    old?.task.cancel()
  }
}

private func downloadURL(_ item: ReadableItem) -> URL {
  URL(fileURLWithPath: "/downloads/\(item.id).\(rootLower(item.format.rawValue))")
}

final class FakeDownloadStorage: Sendable {
  fileprivate let ids: Mutex<ModelStringSet>
  init(_ storedItemIds: ModelStringSet = []) { ids = Mutex(storedItemIds) }
}

final class FakeRemoteDownloadDataSource: RemoteItemDownloadDataSource {
  let sourceType: SourceType
  private let storage: FakeDownloadStorage
  private let downloadFailure: (any Error)?
  private let failingItemIds: ModelStringSet
  private let calls = CurrentValueFlow(0)
  var downloadToLocalStorageCalls: Int { calls.value }
  convenience init(sourceType: SourceType, storedItemIds: ModelStringSet = [], downloadFailure: (any Error)? = nil,
                   failingItemIds: ModelStringSet = []) {
    self.init(sourceType: sourceType, storage: .init(storedItemIds), downloadFailure: downloadFailure,
              failingItemIds: failingItemIds)
  }
  init(sourceType: SourceType, storage: FakeDownloadStorage, downloadFailure: (any Error)? = nil,
       failingItemIds: ModelStringSet = []) {
    self.sourceType = sourceType
    self.storage = storage
    self.downloadFailure = downloadFailure
    self.failingItemIds = failingItemIds
  }
  func storedDocumentUri(item: ReadableItem) -> URL? {
    storage.ids.withLock { $0.contains(item.id) } ? downloadURL(item) : nil
  }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    calls.update { $0 += 1 }
    if let downloadFailure { throw downloadFailure }
    guard supports(item: item), !failingItemIds.contains(item.id) else { return nil }
    storage.ids.withLock { _ = $0.insert(item.id) }
    return storedDocumentUri(item: item)
  }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    storage.ids.withLock { ids in ModelStringSet(items.map(\.id).filter(ids.contains)) }
  }
  func remove(_ id: String) -> Bool {
    storage.ids.withLock { ids in
      guard ids.contains(id) else { return false }
      ids.remove(id)
      return true
    }
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    supports(item: item) && remove(item.id)
  }
}

struct FakeGrimmoryContentRepository: GrimmoryContentDataSource {
  let sourceType = SourceType.GRIMMORY
  private let files: FakeRemoteDownloadDataSource
  init(storedItemIds: ModelStringSet = [], downloadFailure: (any Error)? = nil) {
    self.init(storage: .init(storedItemIds), downloadFailure: downloadFailure)
  }
  init(storage: FakeDownloadStorage, downloadFailure: (any Error)? = nil) {
    files = .init(sourceType: .GRIMMORY, storage: storage, downloadFailure: downloadFailure)
  }
  func storedDocumentUri(item: ReadableItem) -> URL? { files.storedDocumentUri(item: item) }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    try await files.downloadToLocalStorage(item: item)
  }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    try await files.storedDocumentItemIds(items: items)
  }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { files.remove(item.id) }
}

final class BlockingRemoteDownloadDataSource: RemoteItemDownloadDataSource {
  let sourceType: SourceType
  private let started = CurrentValueFlow<[String]>([])
  private let release = TestGate()
  init(sourceType: SourceType) { self.sourceType = sourceType }
  func startedItemIds() -> [String] { started.value }
  var hasStartedFirstDownload: Bool { !started.value.isEmpty }
  @MainActor func awaitFirstDownloadStarted() async throws {
    try await waitForUiState { self.hasStartedFirstDownload }
  }
  func cancelFirstDownload() { release.open() }
  func storedDocumentUri(item: ReadableItem) -> URL? { nil }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    guard supports(item: item) else { return nil }
    var first = false
    started.update {
      first = $0.isEmpty
      $0.append(item.id)
    }
    if first {
      try await release.wait()
      throw CancellationError()
    }
    return downloadURL(item)
  }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet { [] }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}
