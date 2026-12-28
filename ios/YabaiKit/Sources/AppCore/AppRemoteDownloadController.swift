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

  @discardableResult public func onDownloadRemoteItem(
    stateProvider _: AppUiStateProvider, updateState _: AppUiStateUpdater, scope: TaskScope,
    item: ReadableItem, canScheduleSource: @escaping @Sendable (SourceType) -> Bool,
    onResult: @escaping @MainActor @Sendable (DownloadQueueActionResult) -> Void = { _ in }
  ) -> Task<Void, Error> {
    scope.launch { @MainActor [self] in
      try Task.checkCancellation()
      let members = item.isSeriesContainer() ? try await lookup.getSeriesMemberItems(item: item) : []
      try Task.checkCancellation()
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
      try Task.checkCancellation()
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
      try Task.checkCancellation()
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
    try await queue.resolveOpenItem(entryId: entryId)
  }

  public func onDeleteRemoteLocalFile(
    stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, item: ReadableItem, catalog: AppCatalogStateCoordinator? = nil,
    onRemovalFailure: @escaping @MainActor @Sendable () -> Void = {},
    showToast: (AppToastMessage) -> Void = { _ in }
  ) {
    let before = stateProvider()
    let actions = resolveRemoteDownloadActionItems(selectedItem: item, items: before.items)
    let removed = ModelStringSet(actions.map(\.id) + [item.id])
    updateState {
      var state = $0
      state.downloadedRemoteItemIds = ModelStringSet(
        $0.downloadedRemoteItemIds.filter { !removed.contains($0) })
      state.locallyAvailableRemoteItemIds = ModelStringSet(
        $0.locallyAvailableRemoteItemIds.filter { !removed.contains($0) })
      return state
    }
    showToast(
      AppToasts.removedDownload(
        item,
        onUndo: {
          updateState {
            var state = $0
            for id in removed {
              if before.downloadedRemoteItemIds.contains(id) { state.downloadedRemoteItemIds.insert(id) }
              if before.locallyAvailableRemoteItemIds.contains(id) {
                state.locallyAvailableRemoteItemIds.insert(id)
              }
            }
            return state
          }
        },
        onGone: { [self] in
          deleteRemoteLocalFile(stateProvider, updateState, scope, item, catalog, onFailure: onRemovalFailure)
        }))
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
