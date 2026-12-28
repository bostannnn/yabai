import CoreCommon
import CoreModel
import DataRepository
import FeatureDownloads
import YabaiUI

@MainActor public final class AppRemoteDownloadController {
  private let library: AppLibraryActionsCoordinator
  private let queue: RemoteDownloadQueueController
  private let lookup: any ReadableItemLookup
  private let connectivity: RemoteSourceConnectivityPolicy
  private let startup: RemoteSourceConnectivityStartupCoordinator
  // The queue checks the stored URI before it ever takes the per-file lock.
  private(set) var removals: [Task<Void, Error>: ModelStringSet] = [:]
  private var checkedForWaitingDownloads = ModelOrderedSet<SourceType>()

  public init(
    libraryActionsCoordinator: AppLibraryActionsCoordinator,
    remoteDownloadQueueController: RemoteDownloadQueueController,
    readableItemLookup: any ReadableItemLookup,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    remoteSourceConnectivityStartupCoordinator: RemoteSourceConnectivityStartupCoordinator
  ) {
    library = libraryActionsCoordinator
    queue = remoteDownloadQueueController
    lookup = readableItemLookup
    connectivity = remoteSourceConnectivityPolicy
    startup = remoteSourceConnectivityStartupCoordinator
  }

  public func observeEntries() -> ModelFlow<DownloadEntriesSnapshot> { queue.observeEntries() }

  func waitForRemovals(_ items: [ReadableItem]) async throws {
    for (job, ids) in removals where items.contains(where: { ids.contains($0.id) }) {
      try await job.value
    }
    try Task.checkCancellation()
  }

  @discardableResult public func onDownloadRemoteItem(
    stateProvider _: AppUiStateProvider, updateState _: AppUiStateUpdater, scope: TaskScope,
    item: ReadableItem, canScheduleSource: @escaping @Sendable (SourceType) -> Bool,
    onResult: @escaping @MainActor @Sendable (DownloadQueueActionResult) -> Void = { _ in }
  ) -> Task<Void, Error> {
    scope.launch { @MainActor [self] in
      try Task.checkCancellation()
      let members = item.isSeriesContainer() ? try await lookup.getSeriesMemberItems(item: item) : []
      try await waitForRemovals([item] + members)
      let result = try await queue.enqueue(item: item, items: members, canScheduleSource: canScheduleSource)
      try Task.checkCancellation()
      onResult(result)
      if result.outcome == .Queued { try await checkSourceIfUnknown(item.sourceType) }
    }
  }

  @discardableResult public func onDownloadRemoteItems(
    stateProvider _: AppUiStateProvider, updateState _: AppUiStateUpdater, scope: TaskScope,
    items: [ReadableItem], canScheduleSource: @escaping @Sendable (SourceType) -> Bool,
    onResult: @escaping @MainActor @Sendable (DownloadQueueActionResult) -> Void = { _ in }
  ) -> Task<Void, Error> {
    if items.isEmpty {
      return Task.immediate { @MainActor in
        guard !scope.isCancelled else { throw CancellationError() }
        onResult(.init(message: "Nothing selected to download", isError: true, outcome: .NothingSelected))
      }
    }
    return scope.launch { @MainActor [self] in
      let pool = try await downloadSeriesMembers(items) { try await self.lookup.getSeriesMemberItems(item: $0) }
      try await waitForRemovals(items + pool)
      let result = try await queue.enqueueBatch(
        selectedItems: items, allItems: pool,
        canScheduleSource: canScheduleSource)
      try Task.checkCancellation()
      onResult(result)
      if result.outcome == .Queued {
        for source in ModelOrderedSet(items.map(\.sourceType)) { try await checkSourceIfUnknown(source) }
      }
    }
  }

  @discardableResult public func onDownloadAgain(
    stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, item: ReadableItem, canScheduleSource: @escaping @Sendable (SourceType) -> Bool,
    catalog: AppCatalogStateCoordinator? = nil,
    onRemovalFailure: @escaping @MainActor @Sendable () -> Void = {},
    onResult: @escaping @MainActor @Sendable (DownloadQueueActionResult) -> Void
  ) -> Task<Void, Error> {
    scope.launch { @MainActor [self] in
      try Task.checkCancellation()
      let members = item.isSeriesContainer() ? try await lookup.getSeriesMemberItems(item: item) : []
      if !canScheduleSource(item.sourceType) { try await checkSourceIfUnknown(item.sourceType) }
      try await waitForRemovals([item] + members)
      var attemptedRemoval = false
      let remove: @MainActor @Sendable () async throws -> Void = { [self] in
        attemptedRemoval = true
        // The queue verifies the actual file after this refresh.
        try await deleteRemoteLocalFile(stateProvider, updateState, scope, item, catalog, onFailure: {}).value
      }
      let online = canScheduleSource(item.sourceType)
      let result = try await queue.enqueue(
        item: item, items: members,
        removeForReplacement: online ? remove : nil,
        canScheduleSource: canScheduleSource)
      try Task.checkCancellation()
      if attemptedRemoval && result.outcome == .AlreadyAvailable { onRemovalFailure() }
      else if result.outcome == .AlreadyAvailable && (!online || !canScheduleSource(item.sourceType)) {
        onResult(.init(
          message: "Can't reach \(item.sourceType.displayName()). Kept the copy on this device.",
          isError: true, outcome: .AlreadyAvailable))
      } else { onResult(result) }
    }
  }

  // Keep the delete/enqueue pair in the application scope when the reader closes.
  // Only the wait for the local file belongs to this visit.
  package func replaceReaderCopy(
    stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, item: ReadableItem, canScheduleSource: @escaping @Sendable (SourceType) -> Bool,
    catalog: AppCatalogStateCoordinator? = nil,
    onRemovalFailure: @escaping @MainActor @Sendable () -> Void,
    onResult: @escaping @MainActor @Sendable (DownloadQueueActionResult) -> Void
  ) async throws -> Bool {
    try Task.checkCancellation()
    var submitted = false
    try await onDownloadAgain(
      stateProvider: stateProvider, updateState: updateState, scope: scope, item: item,
      canScheduleSource: canScheduleSource, catalog: catalog, onRemovalFailure: onRemovalFailure
    ) { result in
      submitted = result.outcome == .Queued
      onResult(result)
    }.value
    try Task.checkCancellation()
    guard submitted else { return false }
    return try await queue.waitForReaderCopy(item)
  }

  @discardableResult public func scheduleQueuedDownloads(
    scope: TaskScope, canScheduleSource: @escaping @Sendable (SourceType) -> Bool
  ) -> Task<Void, Error> {
    scope.launch { @MainActor [self] in
      try Task.checkCancellation()
      _ = try await queue.ensureScheduled(canScheduleSource: canScheduleSource)
      let waiting = try await queue.waitingSourceTypes()
      try Task.checkCancellation()
      // Record the entire batch before the first probe can suspend.
      let unchecked = waiting.filter { isUnknown($0) && checkedForWaitingDownloads.insert($0) }
      for source in unchecked { try await checkSourceIfUnknown(source) }
    }
  }

  private func checkSourceIfUnknown(_ source: SourceType) async throws {
    try Task.checkCancellation()
    if isUnknown(source) { _ = try await startup.retrySource(sourceType: source) }
  }

  private func isUnknown(_ source: SourceType) -> Bool {
    connectivity.reachabilityFor(source) == .Unknown
  }

  @discardableResult public func cancelDownload(scope: TaskScope, entryId: String) -> Task<Void, Error> {
    scope.launch { [queue] in
      try Task.checkCancellation()
      try await queue.cancel(entryId: entryId)
    }
  }

  @discardableResult public func retryDownload(
    scope: TaskScope, entryId: String, canScheduleSource: @escaping @Sendable (SourceType) -> Bool
  ) -> Task<Void, Error> {
    scope.launch { @MainActor [self] in
      try Task.checkCancellation()
      guard let source = try await queue.retry(entryId: entryId, canScheduleSource: canScheduleSource)
      else { return }
      // A failed job may be the only row for this server after relaunch. Its manual retry needs
      // a fresh probe even when the automatic startup probe has already run.
      if isUnknown(source) || connectivity.isUnavailable(source) {
        _ = try await startup.retrySource(sourceType: source)
      }
    }
  }

  @discardableResult public func removeDownload(scope: TaskScope, entryId: String) -> Task<Void, Error> {
    scope.launch { [queue] in
      try Task.checkCancellation()
      _ = try await queue.remove(entryId: entryId)
    }
  }

  @discardableResult public func clearCompletedDownloads(scope: TaskScope) -> Task<Void, Error> {
    scope.launch { [queue] in
      try Task.checkCancellation()
      _ = try await queue.clearCompleted()
    }
  }

  public func resolveOpenItem(entryId: String) async throws -> ReadableItem? {
    // A completed batch can still point at the old copy while unlink is in flight.
    let pending = removals
    guard let item = try await queue.resolveOpenItem(entryId: entryId) else { return nil }
    let matching = pending.filter { $0.value.contains(item.id) }
    guard !matching.isEmpty else { return item }
    for job in matching.keys { try await job.value }
    try Task.checkCancellation()
    return try await queue.resolveOpenItem(entryId: entryId)
  }

  public func onDeleteRemoteLocalFile(
    stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, item: ReadableItem, catalog: AppCatalogStateCoordinator? = nil,
    onRemovalFailure: @escaping @MainActor @Sendable () -> Void = {},
    onDownloadResult: @escaping @MainActor @Sendable (DownloadQueueActionResult) -> Void = { _ in },
    showToast: @escaping @MainActor @Sendable (AppToastMessage) -> Void = { _ in }
  ) {
    let before = stateProvider()
    let actions = resolveRemoteDownloadActionItems(selectedItem: item, items: before.items)
    let removed = ModelStringSet(actions.map(\.id) + [item.id])
    // Publish the disk result below. A throwing delete must not clear either mark.
    var failed = false
    let deletion = deleteRemoteLocalFile(stateProvider, updateState, scope, item, catalog) {
      failed = true
      onRemovalFailure()
    }
    removals[deletion] = removed
    scope.launch { @MainActor [weak self] in
      defer { self?.removals[deletion] = nil }
      try await deletion.value
    }

    // Undo only the copies that belonged to this removal, even for a partly downloaded series.
    let copies = item.isSeriesContainer() ? actions.filter { before.downloadedRemoteItemIds.contains($0.id) } : actions
    showToast(AppToasts.removedDownload(item) { [self] in
      scope.launch { @MainActor [self] in
        try await deletion.value
        guard !failed else { return }
        var answered = false
        do {
          try await checkSourceIfUnknown(item.sourceType)
          try await waitForRunningCheck(item.sourceType)
          guard connectivity.canScheduleDownload(item.sourceType) else {
            showToast(.init(text: "Can't reach \(item.sourceType.displayName())", icon: .error))
            return
          }
          try await onDownloadRemoteItems(
            stateProvider: stateProvider, updateState: updateState, scope: scope,
            items: try await notYetDownloading(copies), canScheduleSource: connectivity.canScheduleDownload
          ) {
            answered = true
            onDownloadResult($0)
          }.value
        } catch {
          try Task.checkCancellation()
          if isCancellation(error) { throw CancellationError() }
          // The copy is already gone, so an Undo that could not be queued has to say so.
          if !answered { showToast(AppToasts.undoDownloadFailed(item)) }
        }
      }
    })
  }

  /// A server that is being checked right now answers in a moment.
  private func waitForRunningCheck(_ source: SourceType) async throws {
    guard connectivity.reachabilityFor(source) == .Checking else { return }
    for try await states in connectivity.reachabilityFlow where states[source] != .Checking { break }
    try Task.checkCancellation()
  }

  /// The queue refuses a whole batch when one of its books is already on its way, for instance for a list that keeps its
  /// next books downloaded. When all of them are, the batch stays as it is and the queue says so.
  private func notYetDownloading(_ items: [ReadableItem]) async throws -> [ReadableItem] {
    var entries = queue.observeEntries().makeAsyncIterator()
    let active = try await entries.next()?.activeEntries ?? []
    let missing = items.filter { item in !active.contains { $0.trackedItemIds.contains(item.id) } }
    return missing.isEmpty ? items : missing
  }

  @discardableResult private func deleteRemoteLocalFile(
    _ stateProvider: @escaping AppUiStateProvider, _ updateState: @escaping AppUiStateUpdater,
    _ scope: TaskScope, _ item: ReadableItem, _ catalog: AppCatalogStateCoordinator?,
    onFailure: @escaping @MainActor @Sendable () -> Void
  ) -> Task<Void, Error> {
    let before = stateProvider()
    let items = before.items
    let anchor = RemoteItemLocalStateRefreshAnchor(before)
    let ticket = catalog?.refresh.request
    return scope.launch { @MainActor [library] in
      try Task.checkCancellation()
      let result: DeleteRemoteLocalFileResult
      do {
        result = try await library.deleteRemoteLocalFile(item: item, items: items)
      } catch {
        try Task.checkCancellation()
        if isCancellation(error) { throw CancellationError() }
        onFailure()
        return
      }
      try Task.checkCancellation()
      var rescan = false
      updateState { state in
        // A newer check may already have finished, or may have read the file before unlink.
        guard RemoteItemLocalStateRefreshAnchor(state) == anchor, !state.isRemoteItemLocalStateRefreshing,
          ticket.map({ catalog?.refresh.acceptRemoval($0) == true }) ?? true
        else {
          rescan = true
          return state
        }
        return state.withRemoteItemLocalState(
          downloadedRemoteItemIds: result.downloadedRemoteItemIds,
          locallyAvailableRemoteItemIds: result.locallyAvailableRemoteItemIds, isKnown: true)
      }
      if rescan {
        catalog?.refreshDownloadedRemoteItemIdsAsync(
          scope: scope, stateProvider: stateProvider, updateState: updateState, items: items)
      }
      // A refused unlink can return false without throwing. Never report that
      // existing file as a successful fresh download.
      let targets = resolveRemoteDownloadActionItems(selectedItem: item, items: items)
      if targets.contains(where: { result.downloadedRemoteItemIds.contains($0.id) }) {
        onFailure()
        return
      }
    }
  }
}

@MainActor func downloadSeriesMembers(
  _ items: [ReadableItem], members: (ReadableItem) async throws -> [ReadableItem]
) async throws -> [ReadableItem] {
  var pool: [ReadableItem] = []
  for item in distinctBy(items.filter { $0.isSeriesContainer() }, { textKey($0.id) }) {
    try Task.checkCancellation()
    pool += try await members(item)
  }
  try Task.checkCancellation()
  return distinctBy(pool) { textKey($0.id) }
}
