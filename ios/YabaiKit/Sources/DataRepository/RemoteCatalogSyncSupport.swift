import CoreDatabase
import CoreModel
import Synchronization

public struct RemoteCatalogFetch<Entry: Sendable>: Sendable {
  public var libraries: [Library]
  public var entries: [Entry]
  public init(libraries: [Library], entries: [Entry]) {
    self.libraries = libraries
    self.entries = entries
  }
}
extension RemoteCatalogFetch: Equatable where Entry: Equatable {}
extension RemoteCatalogFetch: Hashable where Entry: Hashable {}

public struct RemoteCatalogSyncOutcome<Session: Sendable>: Sendable {
  public var libraryCount: Int
  public var itemCount: Int
  public var supportedFormatCounts: ModelOrderedMap<FormatType, Int>
  public var session: Session?
  private var failureReferences: [RepositoryErrorReference]
  public var progressPushFailures: [any Error] {
    get { failureReferences.map(\.error) }
    set { failureReferences = newValue.map(RepositoryErrorReference.init) }
  }
  public var hasCatalogChanges: Bool
  public init(
    libraryCount: Int, itemCount: Int, supportedFormatCounts: ModelOrderedMap<FormatType, Int>,
    session: Session?, progressPushFailures: [any Error], hasCatalogChanges: Bool = true
  ) {
    self.libraryCount = libraryCount
    self.itemCount = itemCount
    self.supportedFormatCounts = supportedFormatCounts
    self.session = session
    self.failureReferences = progressPushFailures.map(RepositoryErrorReference.init)
    self.hasCatalogChanges = hasCatalogChanges
  }
}
extension RemoteCatalogSyncOutcome: Equatable where Session: Equatable {}
extension RemoteCatalogSyncOutcome: Hashable where Session: Hashable {}

public struct RemoteCatalogProgressPushResult<Session: Sendable>: Sendable {
  public var session: Session?
  private var failureReferences: [RepositoryErrorReference]
  public var failures: [any Error] {
    get { failureReferences.map(\.error) }
    set { failureReferences = newValue.map(RepositoryErrorReference.init) }
  }
  public init(session: Session?, failures: [any Error]) {
    self.session = session
    self.failureReferences = failures.map(RepositoryErrorReference.init)
  }
}
extension RemoteCatalogProgressPushResult: Equatable where Session: Equatable {}
extension RemoteCatalogProgressPushResult: Hashable where Session: Hashable {}

public func finalizeRemoteCatalogSync<Entry: Sendable, Session: Sendable>(
  sourceType: SourceType, fetch: RemoteCatalogFetch<Entry>,
  remoteCatalogWriter: any RemoteCatalogWriter,
  progressSyncStore: (any ProgressSyncStore)?, nowEpochMillis: Int64,
  onProgress: (String, Float) -> Void, savingMessage: String, applyingProgressMessage: String,
  itemOf: (Entry) -> ReadableItem, progressOf: (Entry) -> ReadingProgress?,
  missingRemoteClearsLocal: (Entry) -> Bool = { _ in false },
  remoteClearOverridesLocal: (Entry) -> Bool = { _ in false },
  localRefinesRemote: (ProgressSyncSnapshot, ReadingProgress?) -> Bool = { _, _ in false },
  syncGroups: [RemoteCatalogSyncGroupEntity] = [], writeOnlyChanges: Bool = false,
  pushDirtyProgress: ([ReadableItem]) async throws -> RemoteCatalogProgressPushResult<Session>
) async throws -> RemoteCatalogSyncOutcome<Session> {
  let items = fetch.entries.map(itemOf)
  let stored =
    writeOnlyChanges
    ? try await remoteCatalogWriter.getStoredSourceCatalog(sourceType: sourceType) : nil
  let hasCatalogChanges: Bool
  if let stored {
    onProgress(savingMessage, 0.92)
    let delta = planRemoteCatalogRefresh(
      sourceType: sourceType, libraries: fetch.libraries.map { $0.toEntity() },
      items: items.map { $0.toEntity(updatedAtEpochMillis: nowEpochMillis) }, stored: stored)
    if let delta {
      try await remoteCatalogWriter.applySourceCatalogDelta(delta: delta)
      clearRemoteCatalogProgressItems(
        itemIds: delta.removeItemIds, progressSyncStore: progressSyncStore)
    }
    hasCatalogChanges = delta != nil
  } else {
    // Read the old catalog before replacement, but leave reader state intact until commit.
    var staleItemIds = ModelStringSet()
    if progressSyncStore != nil {
      let incomingItemIds = ModelStringSet(items.map(\.id))
      let previous = try await remoteCatalogWriter.getItemsForSourceType(sourceType: sourceType)
      for item in previous where !incomingItemIds.contains(item.id) {
        staleItemIds.insert(item.id)
      }
    }
    onProgress(savingMessage, 0.92)
    try Task.checkCancellation()
    try await remoteCatalogWriter.replaceSourceCatalog(
      sourceType: sourceType, libraries: fetch.libraries.map { $0.toEntity() },
      items: items.map { $0.toEntity(updatedAtEpochMillis: nowEpochMillis) }, syncGroups: syncGroups
    )
    clearRemoteCatalogProgressItems(itemIds: staleItemIds, progressSyncStore: progressSyncStore)
    hasCatalogChanges = true
  }
  onProgress(applyingProgressMessage, 0.97)
  applyRemoteCatalogProgress(
    entries: fetch.entries, progressSyncStore: progressSyncStore, nowEpochMillis: nowEpochMillis,
    itemOf: itemOf, progressOf: progressOf, missingRemoteClearsLocal: missingRemoteClearsLocal,
    remoteClearOverridesLocal: remoteClearOverridesLocal, localRefinesRemote: localRefinesRemote)
  let pushed = try await pushDirtyProgress(items)
  var counts = ModelOrderedMap<FormatType, Int>()
  for item in items { counts[item.format, default: 0] += 1 }
  return RemoteCatalogSyncOutcome(
    libraryCount: fetch.libraries.count, itemCount: items.count, supportedFormatCounts: counts,
    session: pushed.session, progressPushFailures: pushed.failures,
    hasCatalogChanges: hasCatalogChanges)
}

public func fetchSeriesEntriesWithProgress<Series: Sendable, Entry: Sendable>(
  sourceLabel: String, series: [Series], onProgress: @escaping @Sendable (String, Float) -> Void,
  detailRequestConcurrency: Int = 6, progressSteps: Int = 24,
  fetchEntries: @escaping @Sendable (Series) async throws -> [Entry]
) async throws -> [Entry] {
  if series.isEmpty {
    onProgress("No \(sourceLabel) series to import.", 0.85)
    try Task.checkCancellation()
    return []
  }
  guard detailRequestConcurrency > 0 else { throw RemoteSeriesConcurrencyError() }
  let counters = SeriesProgressCounters()
  onProgress("Loading \(sourceLabel) series 0/\(series.count)...", 0.2)
  let results = try await orderedBoundedMap(series, concurrency: detailRequestConcurrency) {
    entry in
    let result = try await fetchEntries(entry)
    let completed = counters.completed.wrappingAdd(1, ordering: .sequentiallyConsistent).newValue
    if try shouldReportSeriesProgress(
      completed: completed, total: series.count, reportedSeriesCount: counters.reported,
      progressSteps: progressSteps)
    {
      let fraction: Float = 0.2 + (0.65 * Float(completed) / Float(series.count))
      onProgress(
        "Loading \(sourceLabel) series \(completed)/\(series.count)...", clamped(fraction, 0, 0.85))
    }
    return result
  }
  return results.flatMap { $0 }
}

/// Kotlin Semaphore rejects nonpositive permits; integer division by zero is a different error.
public struct RemoteSeriesConcurrencyError: Error, Equatable { public init() {} }
public struct RemoteProgressStepsError: Error, Equatable { public init() {} }

public func shouldReportSeriesProgress(
  completed: Int, total: Int, reportedSeriesCount: borrowing Atomic<Int>, progressSteps: Int = 24
) throws -> Bool {
  if completed <= 0 || total <= 0 { return false }
  if completed >= total {
    reportedSeriesCount.store(completed, ordering: .sequentiallyConsistent)
    return true
  }
  guard progressSteps != 0 else { throw RemoteProgressStepsError() }
  let minReportStep = max(total / progressSteps, 1)
  let lastReported = reportedSeriesCount.load(ordering: .sequentiallyConsistent)
  let shouldReport = completed == 1 || completed &- lastReported >= minReportStep
  if shouldReport { reportedSeriesCount.store(completed, ordering: .sequentiallyConsistent) }
  return shouldReport
}

private final class SeriesProgressCounters: Sendable {
  let completed = Atomic<Int>(0)
  let reported = Atomic<Int>(0)
}

// At most `concurrency` children are active. Index the results, as Kotlin awaitAll retains input
// order even when later requests finish first. Throwing cancels and joins all remaining children.
func orderedBoundedMap<Input: Sendable, Output: Sendable>(
  _ inputs: [Input], concurrency: Int,
  transform: @escaping @Sendable (Input) async throws -> Output
) async throws -> [Output] {
  try await withThrowingTaskGroup(of: (Int, Output).self) { group in
    var pending = inputs.enumerated().makeIterator()
    for _ in 0..<min(concurrency, inputs.count) {
      if let (index, input) = pending.next() {
        group.addTask {
          try Task.checkCancellation()
          return (index, try await transform(input))
        }
      }
    }
    var results: [Int: Output] = [:]
    do {
      while let (index, result) = try await group.next() {
        results[index] = result
        if let (nextIndex, input) = pending.next() {
          group.addTask {
            try Task.checkCancellation()
            return (nextIndex, try await transform(input))
          }
        }
      }
    } catch {
      group.cancelAll()
      throw error
    }
    // Unlike coroutineScope, a Swift task group can drain normally after parent cancellation.
    try Task.checkCancellation()
    return inputs.indices.compactMap { results[$0] }
  }
}

package protocol RemoteCatalogItemRestoring: Sendable {
  func restoreItem(itemId: String)
}

public func applyRemoteCatalogProgress<Entry>(
  entries: [Entry], progressSyncStore: (any ProgressSyncStore)?, nowEpochMillis: Int64,
  itemOf: (Entry) -> ReadableItem, progressOf: (Entry) -> ReadingProgress?,
  missingRemoteClearsLocal: (Entry) -> Bool, remoteClearOverridesLocal: (Entry) -> Bool,
  localRefinesRemote: (ProgressSyncSnapshot, ReadingProgress?) -> Bool = { _, _ in false }
) {
  guard let store = progressSyncStore else { return }
  let restorer = store as? any RemoteCatalogItemRestoring
  for entry in entries {
    let item = itemOf(entry)
    // A book can return without a remote position. Allow reader saves in that case too.
    restorer?.restoreItem(itemId: item.id)
    applyRemoteProgressSyncDecision(
      store: store, item: item, pageCount: item.pageCount,
      decision: decideRemoteProgressSync(
        local: store.getProgress(item: item), remote: progressOf(entry),
        nowEpochMillis: nowEpochMillis,
        missingRemoteClearsLocal: missingRemoteClearsLocal(entry),
        remoteClearOverridesLocal: remoteClearOverridesLocal(entry),
        localRefinesRemote: localRefinesRemote))
  }
}

public func clearRemoteCatalogProgressItems(
  itemIds: ModelStringSet, progressSyncStore: (any ProgressSyncStore)?
) {
  guard let store = progressSyncStore else { return }
  for id in itemIds { store.clearItem(itemId: id) }
}
