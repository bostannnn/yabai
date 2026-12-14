import CoreDatabase
import CoreModel
import DataRepository
import os

public protocol DownloadQueueStore: Sendable {
  func observeEntries() -> ModelFlow<DownloadEntriesSnapshot>
  func getEntries() async throws -> [DownloadEntry]
  func getEntry(entryId: String) async throws -> DownloadEntry?
  func putEntry(entry: DownloadEntry) async throws
  func putEntryIfNoActiveTrackedItems(entry: DownloadEntry) async throws -> Bool
  func retryEntryIfNoOtherActiveTrackedItems(entryId: String) async throws -> Bool
  func updateStatus(
    entryId: String, status: DownloadEntryStatus, currentItemId: String?, currentItemTitle: String?,
    errorMessage: String?, completedAtEpochMillis: Int64?) async throws
  @discardableResult func updateStatusIfCurrentStatusIn(
    entryId: String, expectedStatuses: Set<DownloadEntryStatus>, status: DownloadEntryStatus,
    currentItemId: String?, currentItemTitle: String?, errorMessage: String?,
    completedAtEpochMillis: Int64?
  ) async throws -> Bool
  func updateProgress(
    entryId: String, completedItemIds: ModelStringSet, currentItemId: String?,
    currentItemTitle: String?) async throws
  func updateProgressIfCurrentStatus(
    entryId: String, expectedStatus: DownloadEntryStatus, completedItemIds: ModelStringSet,
    currentItemId: String?, currentItemTitle: String?) async throws -> Bool
  @discardableResult func deleteEntry(entryId: String) async throws -> Int
}

// Default arguments forward to the requirements, including through an existential store.
extension DownloadQueueStore {
  public func updateProgressIfCurrentStatus(
    entryId: String, expectedStatus: DownloadEntryStatus, completedItemIds: ModelStringSet,
    currentItemId: String?, currentItemTitle: String?
  ) async throws -> Bool {
    guard try await getEntry(entryId: entryId)?.status == expectedStatus else { return false }
    try await updateProgress(
      entryId: entryId, completedItemIds: completedItemIds, currentItemId: currentItemId,
      currentItemTitle: currentItemTitle)
    return true
  }

  public func updateStatus(
    entryId: String, status: DownloadEntryStatus, currentItemId: String? = nil,
    currentItemTitle: String? = nil, errorMessage: String? = nil,
    completedAtEpochMillis: Int64? = nil
  ) async throws {
    try await updateStatus(
      entryId: entryId, status: status, currentItemId: currentItemId,
      currentItemTitle: currentItemTitle, errorMessage: errorMessage,
      completedAtEpochMillis: completedAtEpochMillis)
  }
  @discardableResult public func updateStatusIfCurrentStatusIn(
    entryId: String, expectedStatuses: Set<DownloadEntryStatus>, status: DownloadEntryStatus,
    currentItemId: String? = nil, currentItemTitle: String? = nil, errorMessage: String? = nil,
    completedAtEpochMillis: Int64? = nil
  ) async throws -> Bool {
    try await updateStatusIfCurrentStatusIn(
      entryId: entryId, expectedStatuses: expectedStatuses, status: status,
      currentItemId: currentItemId, currentItemTitle: currentItemTitle, errorMessage: errorMessage,
      completedAtEpochMillis: completedAtEpochMillis)
  }
}

public final class DatabaseDownloadQueueStore: DownloadQueueStore {
  private static let logger = Logger(
    subsystem: "com.example.unifiedreader", category: "DownloadQueueStore")
  private let downloadQueueDao: DownloadQueueDao
  private let timeProvider: @Sendable () -> Int64
  private let enqueueMutex = AsyncMutex()
  public init(
    downloadQueueDao: DownloadQueueDao,
    timeProvider: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    self.downloadQueueDao = downloadQueueDao
    self.timeProvider = timeProvider
  }
  // An unreadable payload must not end the observation or block recovery of unrelated work.
  // Leave the original row intact, as for a source from a different app version.
  private static func decode(_ row: DownloadQueueEntryEntity) throws -> DownloadEntry? {
    do { return try row.toDomainOrNull() }
    catch is DownloadError {
      logger.warning("Skipping malformed download queue entry \(row.id, privacy: .private)")
      return nil
    }
  }
  public func observeEntries() -> ModelFlow<DownloadEntriesSnapshot> {
    ModelFlow { [downloadQueueDao] in
      AsyncThrowingStream { continuation in
        // The iterator owns this forwarding task; termination cancels the DAO observation.
        let task = Task {
          do {
            for try await entities in downloadQueueDao.observeAll() {
              continuation.yield(
                try DownloadEntriesSnapshot(
                  entries: entities.compactMap(Self.decode)))
            }
            continuation.finish()
          } catch { continuation.finish(throwing: error) }
        }
        continuation.onTermination = { _ in task.cancel() }
      }
    }
  }
  public func getEntries() async throws -> [DownloadEntry] {
    try await downloadQueueDao.getAll().compactMap(Self.decode)
  }
  public func getEntry(entryId: String) async throws -> DownloadEntry? {
    try await downloadQueueDao.getById(entryId: entryId).flatMap(Self.decode)
  }
  public func putEntry(entry: DownloadEntry) async throws {
    try await downloadQueueDao.insertOrReplace(entry: entry.toEntity())
  }
  public func putEntryIfNoActiveTrackedItems(entry: DownloadEntry) async throws -> Bool {
    try await enqueueMutex.withLock {
      let entries = try await self.getEntries()
      if entries.hasActiveTrackedItemOverlap(
        trackedItemIds: entry.trackedItemIds, ignoredEntryId: nil)
      {
        return false
      }
      try await self.putEntry(entry: entry)
      return true
    }
  }
  public func retryEntryIfNoOtherActiveTrackedItems(entryId: String) async throws -> Bool {
    try await enqueueMutex.withLock {
      let entries = try await self.getEntries()
      guard let entry = entries.first(where: { textEquals($0.id, entryId) }), entry.canRetry
      else { return false }
      if entries.hasActiveTrackedItemOverlap(
        trackedItemIds: entry.trackedItemIds, ignoredEntryId: entryId)
      {
        return false
      }
      // A stale Retry must never recreate a removed row or reset an active worker.
      return try await self.updateStatusIfCurrentStatusIn(
        entryId: entryId, expectedStatuses: [entry.status], status: .Queued)
    }
  }
  public func updateStatus(
    entryId: String, status: DownloadEntryStatus, currentItemId: String?, currentItemTitle: String?,
    errorMessage: String?, completedAtEpochMillis: Int64?
  ) async throws {
    try await downloadQueueDao.updateStatus(
      entryId: entryId, status: status.rawValue, currentItemId: currentItemId,
      currentItemTitle: currentItemTitle, errorMessage: errorMessage,
      updatedAtEpochMillis: timeProvider(), completedAtEpochMillis: completedAtEpochMillis)
  }
  @discardableResult public func updateStatusIfCurrentStatusIn(
    entryId: String, expectedStatuses: Set<DownloadEntryStatus>, status: DownloadEntryStatus,
    currentItemId: String?, currentItemTitle: String?, errorMessage: String?,
    completedAtEpochMillis: Int64?
  ) async throws -> Bool {
    try await downloadQueueDao.updateStatusIfCurrentStatusIn(
      entryId: entryId, expectedStatuses: expectedStatuses.map(\.rawValue), status: status.rawValue,
      currentItemId: currentItemId, currentItemTitle: currentItemTitle, errorMessage: errorMessage,
      updatedAtEpochMillis: timeProvider(), completedAtEpochMillis: completedAtEpochMillis) > 0
  }
  public func updateProgress(
    entryId: String, completedItemIds: ModelStringSet, currentItemId: String?,
    currentItemTitle: String?
  ) async throws {
    try await downloadQueueDao.updateProgress(
      entryId: entryId, completedItemIdsEncoded: encodeStringList(Array(completedItemIds)),
      currentItemId: currentItemId, currentItemTitle: currentItemTitle,
      updatedAtEpochMillis: timeProvider())
  }
  public func updateProgressIfCurrentStatus(
    entryId: String, expectedStatus: DownloadEntryStatus, completedItemIds: ModelStringSet,
    currentItemId: String?, currentItemTitle: String?
  ) async throws -> Bool {
    try await downloadQueueDao.updateProgress(
      entryId: entryId, completedItemIdsEncoded: encodeStringList(Array(completedItemIds)),
      currentItemId: currentItemId, currentItemTitle: currentItemTitle,
      updatedAtEpochMillis: timeProvider(), expectedStatus: expectedStatus.rawValue) > 0
  }
  @discardableResult public func deleteEntry(entryId: String) async throws -> Int {
    try await downloadQueueDao.deleteById(entryId: entryId)
  }
}

extension Array where Element == DownloadEntry {
  internal func hasActiveTrackedItemOverlap(trackedItemIds: ModelStringSet, ignoredEntryId: String?)
    -> Bool
  {
    contains { entry in
      !(ignoredEntryId.map { textEquals(entry.id, $0) } ?? false) && entry.status.isActive
        && entry.trackedItemIds.contains { trackedItemIds.contains($0) }
    }
  }
}
