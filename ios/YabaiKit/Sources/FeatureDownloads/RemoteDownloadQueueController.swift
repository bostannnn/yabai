import CoreModel
import DataRepository
import Foundation

public struct DownloadQueueActionResult: Hashable, Sendable {
  public let message: String
  public let isError: Bool
  public let outcome: DownloadQueueOutcome
  public let entryId: String?
  public init(message: String, isError: Bool = false, outcome: DownloadQueueOutcome = .Queued, entryId: String? = nil) {
    self.entryId = entryId
    self.message = message
    self.isError = isError
    self.outcome = outcome
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.message, rhs.message) && lhs.isError == rhs.isError && lhs.outcome == rhs.outcome
      && lhs.entryId == rhs.entryId
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(message))
    hasher.combine(isError)
    hasher.combine(outcome)
    hasher.combine(entryId)
  }
}
public enum DownloadQueueOutcome: Hashable, Sendable {
  case Queued, AlreadyQueued, AlreadyAvailable, MixedSources, NothingSelected
}
public protocol DownloadWorkScheduler: Sendable {
  func scheduleEntry(entryId: String)
  func cancelEntry(entryId: String)
  /// Stop after the controller persisted the reason. Returns whether a worker can settle the row.
  @discardableResult func interruptEntry(entryId: String, paused: Bool) -> Bool
}

extension DownloadWorkScheduler {
  @discardableResult public func interruptEntry(entryId: String, paused: Bool) -> Bool {
    if !paused { cancelEntry(entryId: entryId) }
    return true
  }
}

public final class RemoteDownloadQueueController: Sendable {
  // Serialize list actions across their store suspensions. Cancel and reachability changes must
  // remain responsive while Remove is awaiting file I/O. Retry and replacement take both locks.
  private let listActions = AsyncMutex()
  private let scheduling = AsyncMutex()
  private let store: any DownloadQueueStore
  private let scheduler: any DownloadWorkScheduler
  private let remoteDownloadDataSources: [any RemoteItemDownloadDataSource]
  private let timeProvider: @Sendable () -> Int64
  public init(
    store: any DownloadQueueStore, scheduler: any DownloadWorkScheduler,
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    timeProvider: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    self.store = store
    self.scheduler = scheduler
    self.remoteDownloadDataSources = remoteDownloadDataSources
    self.timeProvider = timeProvider
  }
  public func observeEntries() -> ModelFlow<DownloadEntriesSnapshot> { store.observeEntries() }

  // Start after enqueue commits. An immediate completion may never have produced
  // a visible "removed" state, and an older completed row may refer to a deleted file.
  package func waitForReaderCopy(_ item: ReadableItem) async throws -> Bool {
    guard let source = remoteDownloadDataSources.downloadDataSourceFor(item: item) else { return false }
    for try await snapshot in observeEntries() {
      try Task.checkCancellation()
      if source.storedDocumentUri(item: item) != nil { return true }
      guard snapshot.entries.contains(where: {
        $0.sourceType == item.sourceType && $0.status.isActive && $0.trackedItemIds.contains(item.id)
      }) else { return false }
    }
    return false
  }

  public func enqueue(
    item: ReadableItem, items: [ReadableItem],
    removeForReplacement: (@MainActor @Sendable () async throws -> Void)? = nil,
    canScheduleSource: @Sendable (SourceType) -> Bool = { _ in true }
  ) async throws -> DownloadQueueActionResult {
    try await enqueueResolvedSelection(
      selectedItems: [item], allItems: items, selectedItemId: item.id,
      selectedItemTitle: item.libraryDisplayLabel(),
      alreadyAvailableMessage: "\(item.libraryDisplayLabel()) is already on this device",
      alreadyQueuedMessage: "\(item.libraryDisplayLabel()) is already downloading",
      removeForReplacement: removeForReplacement,
      canScheduleSource: canScheduleSource)
  }
  public func enqueueBatch(
    selectedItems: [ReadableItem], allItems: [ReadableItem],
    canScheduleSource: @Sendable (SourceType) -> Bool = { _ in true }
  ) async throws -> DownloadQueueActionResult {
    let distinct = distinctBy(selectedItems) { textKey($0.id) }
    guard let first = distinct.first else {
      return DownloadQueueActionResult(
        message: "Nothing selected to download", isError: true, outcome: .NothingSelected)
    }
    if distinct.count == 1 {
      return try await enqueue(item: first, items: allItems, canScheduleSource: canScheduleSource)
    }
    return try await enqueueResolvedSelection(
      selectedItems: distinct, allItems: allItems, selectedItemId: first.id,
      selectedItemTitle: "\(distinct.count) selected items",
      alreadyAvailableMessage: "These are already on this device",
      alreadyQueuedMessage: "Some of these are already downloading",
      canScheduleSource: canScheduleSource)
  }
  private func enqueueResolvedSelection(
    selectedItems: [ReadableItem], allItems: [ReadableItem],
    selectedItemId: String, selectedItemTitle: String, alreadyAvailableMessage: String,
    alreadyQueuedMessage: String,
    removeForReplacement: (@MainActor @Sendable () async throws -> Void)? = nil,
    canScheduleSource: @Sendable (SourceType) -> Bool
  ) async throws -> DownloadQueueActionResult {
    try await listActions.lock()
    defer { listActions.unlock() }
    let resolved = distinctBy(
      selectedItems.flatMap { resolveRemoteDownloadActionItems(selectedItem: $0, items: allItems) }
    ) { textKey($0.id) }
    let actionItems = resolved.filter { item in
      guard let source = remoteDownloadDataSources.downloadDataSourceFor(item: item) else {
        return false
      }
      return removeForReplacement != nil || source.storedDocumentUri(item: item) == nil
    }
    guard let first = actionItems.first else {
      return DownloadQueueActionResult(message: alreadyAvailableMessage, outcome: .AlreadyAvailable)
    }
    guard actionItems.allSatisfy({ $0.sourceType == first.sourceType }) else {
      return DownloadQueueActionResult(
        message: "Pick books from one source to download them together", isError: true,
        outcome: .MixedSources)
    }
    let now = timeProvider()
    let entry = DownloadEntry(
      id: UUID().uuidString.lowercased(), selectedItemId: selectedItemId,
      selectedItemTitle: selectedItemTitle, sourceType: first.sourceType,
      actionItems: actionItems.map { $0.toQueuedDownloadItem() },
      trackedItemIds: ModelStringSet(selectedItems.map(\.id) + actionItems.map(\.id)),
      completedItemIds: [], status: .Queued,
      createdAtEpochMillis: now, updatedAtEpochMillis: now)
    // Reserve the entry before unlinking. A reachability update must not start its
    // worker while the old copy is still visible.
    if removeForReplacement != nil { try await scheduling.lock() }
    defer { if removeForReplacement != nil { scheduling.unlock() } }
    guard try await store.putEntryIfNoActiveTrackedItems(entry: entry) else {
      return DownloadQueueActionResult(
        message: alreadyQueuedMessage, isError: true, outcome: .AlreadyQueued)
    }
    let online = canScheduleSource(entry.sourceType)
    if let removeForReplacement {
      // The library refresh can fail after unlink succeeded. Keep the reservation
      // for any missing file even if the refresh reported a removal failure.
      if online { try await removeForReplacement() }
      if !online || actionItems.allSatisfy({ item in
        remoteDownloadDataSources.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item) != nil
      }) {
        try await store.deleteEntry(entryId: entry.id)
        return DownloadQueueActionResult(message: alreadyAvailableMessage, outcome: .AlreadyAvailable)
      }
    }
    try await submitOrPause(entry, online: online)
    if !online {
      return DownloadQueueActionResult(message: "Waiting for \(entry.sourceType.displayName())", entryId: entry.id)
    }
    return DownloadQueueActionResult(
      message: actionItems.count == 1 && selectedItems.count == 1
        ? "Downloading \(selectedItemTitle)"
        : actionItems.count == 1 ? "Downloading 1 file" : "Downloading \(actionItems.count) files",
      entryId: entry.id)
  }
  private func submitOrPause(_ entry: DownloadEntry, online: Bool) async throws {
    if online {
      scheduler.scheduleEntry(entryId: entry.id)
    } else {
      // The offline event may already have been delivered before this item was added.
      try await store.updateStatusIfCurrentStatusIn(
        entryId: entry.id, expectedStatuses: [.Queued], status: .PausedConnectivity)
    }
  }
  public func cancel(entryId: String) async throws {
    try await scheduling.lock()
    defer { scheduling.unlock() }
    // A worker can start or stop between the read and the write. Retry that comparison only
    // while the row is still cancellable, so a system stop cannot swallow a user cancel.
    while let entry = try await store.getEntry(entryId: entryId), entry.canCancel {
      let running = entry.status == .Running
      guard try await store.updateStatusIfCurrentStatusIn(
        entryId: entryId, expectedStatuses: [entry.status], status: running ? .Canceling : .Canceled,
        completedAtEpochMillis: running ? nil : timeProvider())
      else { continue }
      if !scheduler.interruptEntry(entryId: entryId, paused: false) && running {
        // A Running row restored before its first worker starts has nobody left to settle it.
        try await store.updateStatusIfCurrentStatusIn(
          entryId: entryId, expectedStatuses: [.Canceling], status: .Canceled,
          completedAtEpochMillis: timeProvider())
      }
      return
    }
  }
  @discardableResult public func retry(
    entryId: String, canScheduleSource: @Sendable (SourceType) -> Bool = { _ in true }
  ) async throws -> SourceType? {
    try await listActions.lock()
    defer { listActions.unlock() }
    try await scheduling.lock()
    defer { scheduling.unlock() }
    guard let entry = try await store.getEntry(entryId: entryId), entry.canRetry,
      try await store.retryEntryIfNoOtherActiveTrackedItems(entryId: entryId)
    else { return nil }
    if canScheduleSource(entry.sourceType) { scheduler.scheduleEntry(entryId: entryId) }
    return entry.sourceType
  }
  public func remove(entryId: String) async throws -> Bool {
    try await listActions.lock()
    defer { listActions.unlock() }
    guard let entry = try await store.getEntry(entryId: entryId), entry.canRemove
    else { return false }
    // A newer batch may now own the same file. Removing the older history must keep that copy.
    let otherEntries = try await store.getEntries().filter { !textEquals($0.id, entryId) }
    let protected = ModelStringSet(otherEntries.flatMap { other -> [String] in
      if other.status.isActive { return Array(other.trackedItemIds) }
      // A stale history row from before "Download again" makes no claim on the new file.
      guard other.updatedAtEpochMillis >= entry.updatedAtEpochMillis else { return [] }
      return Array(other.completedItemIds)
    })
    let completed = try entry.actionItems.filter { entry.completedItemIds.contains($0.id) }.map {
      try $0.toReadableItem()
    }
    var remaining = entry.completedItemIds
    for item in completed {
      try Task.checkCancellation()
      if protected.contains(item.id) {
        remaining.remove(item.id)
        continue
      }
      guard let source = remoteDownloadDataSources.downloadDataSourceFor(item: item) else {
        try await store.updateProgress(
          entryId: entryId, completedItemIds: remaining, currentItemId: entry.currentItemId,
          currentItemTitle: entry.currentItemTitle)
        return false
      }
      if source.storedDocumentUri(item: item) == nil {
        remaining.remove(item.id)
        continue
      }
      guard try await source.deleteStoredDocument(item: item) else {
        try await store.updateProgress(
          entryId: entryId, completedItemIds: remaining, currentItemId: entry.currentItemId,
          currentItemTitle: entry.currentItemTitle)
        return false
      }
      remaining.remove(item.id)
    }
    return try await store.deleteEntry(entryId: entryId) > 0
  }
  public func clearCompleted() async throws -> Int {
    try await listActions.lock()
    defer { listActions.unlock() }
    var removed = 0
    for entry in try await store.getEntries()
    where entry.status == .Completed || entry.status == .Canceled {
      if try await store.deleteEntry(entryId: entry.id) > 0 { removed += 1 }
    }
    return removed
  }
  public func resolveOpenItem(entryId: String) async throws -> ReadableItem? {
    guard let entry = try await store.getEntry(entryId: entryId), entry.status == .Completed else {
      return nil
    }
    for actionItem in entry.actionItems where entry.completedItemIds.contains(actionItem.id) {
      let item = try actionItem.toReadableItem()
      if remoteDownloadDataSources.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item)
        != nil
      {
        return item
      }
    }
    return nil
  }
  public func waitingSourceTypes() async throws -> ModelOrderedSet<SourceType> {
    ModelOrderedSet(
      try await store.getEntries().filter { [.Queued, .PausedConnectivity].contains($0.status) }
        .map(\.sourceType))
  }
  public func ensureScheduled(canScheduleSource: @Sendable (SourceType) -> Bool = { _ in true })
    async throws -> Int
  {
    try await scheduling.lock()
    defer { scheduling.unlock() }
    let entries = try await store.getEntries()
    for entry in entries where entry.status == .Canceling {
      try await store.updateStatusIfCurrentStatusIn(
        entryId: entry.id, expectedStatuses: [.Canceling], status: .Canceled,
        completedAtEpochMillis: timeProvider())
    }
    for entry in entries
    where [.Queued, .Running].contains(entry.status) && !canScheduleSource(entry.sourceType) {
      if try await store.updateStatusIfCurrentStatusIn(
        entryId: entry.id, expectedStatuses: [.Queued, .Running], status: .PausedConnectivity,
        currentItemId: entry.currentItemId, currentItemTitle: entry.currentItemTitle)
      {
        scheduler.interruptEntry(entryId: entry.id, paused: true)
      }
    }
    let pending = entries.filter {
      [.Queued, .PausedConnectivity, .Running].contains($0.status)
        && canScheduleSource($0.sourceType)
    }
    for entry in pending { scheduler.scheduleEntry(entryId: entry.id) }
    return pending.count
  }
}
extension ReadableItem {
  fileprivate func toQueuedDownloadItem() -> QueuedDownloadItem {
    QueuedDownloadItem(
      id: id, sourceType: sourceType, libraryId: libraryId, remoteId: remoteId,
      remoteFileId: remoteFileId, remoteFileType: remoteFileType, title: libraryDisplayLabel(),
      formatName: format.rawValue,
      pageCount: pageCount, coverUrl: coverUrl, comicSeries: comicMetadata?.series,
      comicIssueTitle: comicMetadata?.issueTitle,
      comicVolume: comicMetadata?.volume, comicIssueNumber: comicMetadata?.issueNumber)
  }
}
