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
      let members = try await lookup.getSeriesMemberItems(item: item)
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
      var pool: [ReadableItem] = []
      for item in items {
        try Task.checkCancellation()
        pool += try await lookup.getSeriesMemberItems(item: item)
      }
      try Task.checkCancellation()
      let result = try await queue.enqueueBatch(
        selectedItems: items, allItems: distinctBy(pool) { textKey($0.id) },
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
    onResult: @escaping @MainActor @Sendable (DownloadQueueActionResult) -> Void
  ) -> Task<Void, Error> {
    deleteRemoteLocalFile(stateProvider, updateState, scope, item) { [self] in
      onDownloadRemoteItem(
        stateProvider: stateProvider, updateState: updateState, scope: scope, item: item,
        canScheduleSource: canScheduleSource, onResult: onResult)
    }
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
    scope.launch { [queue] in
      try Task.checkCancellation()
      try await queue.retry(entryId: entryId, canScheduleSource: canScheduleSource)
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
    scope: TaskScope, item: ReadableItem, showToast: (AppToastMessage) -> Void = { _ in }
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
          deleteRemoteLocalFile(stateProvider, updateState, scope, item)
        }))
  }

  @discardableResult private func deleteRemoteLocalFile(
    _ stateProvider: AppUiStateProvider, _ updateState: @escaping AppUiStateUpdater,
    _ scope: TaskScope, _ item: ReadableItem,
    then: @escaping @MainActor @Sendable () -> Void = {}
  ) -> Task<Void, Error> {
    // Deletion replaces both complete availability sets. Snapshot the full library before suspension.
    let items = stateProvider().items
    return scope.launch { @MainActor [library] in
      try Task.checkCancellation()
      let result = try await library.deleteRemoteLocalFile(item: item, items: items)
      try Task.checkCancellation()
      updateState {
        $0.withRemoteItemLocalState(
          downloadedRemoteItemIds: result.downloadedRemoteItemIds,
          locallyAvailableRemoteItemIds: result.locallyAvailableRemoteItemIds, isKnown: true)
      }
      then()
    }
  }
}
