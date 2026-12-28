import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureReaderCore

@MainActor public final class AppReaderCoordinator {
  let opening: AppReaderOpening
  package var remoteReaderIssue: RemoteReaderIssue? { opening.issue }
  private let completion: AppReaderCompletion
  private let progress: AppLibraryProgressRefreshCoordinator
  private let pending: AppPendingProgressFlushCoordinator
  private var positions = ModelStringMap<LibraryScrollPosition>()
  private var completionRequest: UInt64 = 0
  private(set) var readerOpenCount: UInt64 = 0

  @discardableResult private func invalidateSelection() -> UInt64 {
    completionRequest &+= 1
    opening.invalidateSelection()
    return completionRequest
  }

  private func stillReading(_ request: UInt64, _ id: String, _ state: AppUiState) -> Bool {
    !Task.isCancelled && request == completionRequest && state.activeReader != nil
      && state.selectedItemId.map(textKey) == textKey(id)
  }

  func didOpenImport() {
    invalidateSelection()
    readerOpenCount &+= 1
  }

  public init(
    libraryProgressRefreshCoordinator: AppLibraryProgressRefreshCoordinator,
    syncItemProgressUseCase: SyncItemProgressUseCase,
    pendingProgressFlushCoordinator: AppPendingProgressFlushCoordinator,
    nextItemResolver: AppReaderNextItemResolver, readableItemLookup: any ReadableItemLookup,
    readableAccessResolver: ReadableAccessResolver,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    remoteReaderContentPreparer: RemoteReaderContentPreparer,
    readerWorkCoordinator: ReaderWorkCoordinator = .init(),
    sleep: @escaping @Sendable (Int64) async throws -> Void = {
      try await Task.sleep(for: .milliseconds($0))
    }
  ) {
    progress = libraryProgressRefreshCoordinator
    pending = pendingProgressFlushCoordinator
    opening = AppReaderOpening(
      sync: syncItemProgressUseCase, access: readableAccessResolver,
      connectivity: remoteSourceConnectivityPolicy, preparer: remoteReaderContentPreparer,
      work: readerWorkCoordinator, pending: pendingProgressFlushCoordinator, sleep: sleep)
    completion = AppReaderCompletion(lookup: readableItemLookup, resolver: nextItemResolver)
  }

  public func onTopLevelSelected(destination: TopLevelDestination, updateState: AppUiStateUpdater) {
    invalidateSelection()
    updateState {
      var state = $0
      state.topLevel = destination
      state.selectedReaderOpenMode = .Default
      if state.selectedItemId == nil { state.selectedReaderItem = nil }
      return state
    }
  }

  public func onLibrarySourceSelected(sourceType: SourceType, updateState: AppUiStateUpdater) {
    invalidateSelection()
    updateState {
      var state = $0
      state.topLevel = .Library
      state.selectedSource = sourceType
      state.selectedItemId = nil
      state.activeReader = nil
      state.selectedReaderOpenMode = .Default
      state.selectedReaderItem = nil
      state.selectedSeriesKeys = [:]
      return state
    }
  }

  @discardableResult public func onItemSelected(
    item: ReadableItem, updateState: @escaping AppUiStateUpdater, scope: TaskScope,
    refreshProgress: @escaping ReaderProgressRefresh, onSyncFailures: @escaping PendingSyncFailureReporter,
    selectedReaderItem: ReadableItem? = nil, openMode: ReaderOpenMode = .Default,
    skipProgressSyncBeforeOpen: Bool = false
  ) -> Task<Void, Error>? {
    completionRequest &+= 1
    // An older import must yield to the tap even while a remote book is opening.
    if !item.isSeriesContainer() { readerOpenCount &+= 1 }
    // Also protect the reader from imports started between the tap and the open.
    let publish: AppUiStateUpdater = { [self] change in
      updateState { state in
        let next = change(state)
        if next.activeReader != nil { readerOpenCount &+= 1 }
        return next
      }
    }
    return opening.select(
      item, updateState: publish, scope: scope, refresh: refreshProgress, report: onSyncFailures,
      retained: selectedReaderItem, mode: openMode, skipSync: skipProgressSyncBeforeOpen)
  }

  // Access-order LinkedHashMap. Even an unchanged write touches the entry.
  public func libraryScrollPositionFor(contextKey: String) -> LibraryScrollPosition {
    guard let position = positions[contextKey] else { return .init() }
    onLibraryScrollPositionChanged(contextKey: contextKey, position: position)
    return position
  }

  public func onLibraryScrollPositionChanged(contextKey: String, position: LibraryScrollPosition) {
    positions[contextKey] = nil
    positions[contextKey] = position
    if positions.count > 64, let eldest = positions.keys.first { positions[eldest] = nil }
  }

  public func clearLibraryScrollPosition(contextKey: String) { positions[contextKey] = nil }

  @discardableResult public func onBackPressed(
    stateProvider: AppUiStateProvider, updateState: AppUiStateUpdater, scope: TaskScope,
    catalogItemsProvider: () -> [ReadableItem], refreshProgress: ReaderProgressRefresh,
    onSyncFailures: @escaping PendingSyncFailureReporter
  ) -> Task<Void, Error>? {
    invalidateSelection()
    let before = stateProvider()
    let wasOpen = before.activeReader != nil && before.selectedItem != nil
    updateState {
      var state = $0
      if state.activeReader != nil {
        state.activeReader = nil
        state.selectedItemId = nil
        state.selectedReaderOpenMode = .Default
        state.selectedReaderItem = nil
        state.readerCompletionState = nil
      } else if let source = SourceType.allCases.first(where: { state.selectedSeriesKeys[$0] != nil }) {
        state.selectedSeriesKeys[source] = nil
      } else {
        state.selectedItemId = nil
      }
      return state
    }
    let job =
      wasOpen
      ? pending.flushPendingProgress(
        catalogItems: catalogItemsProvider(), selectedItem: before.selectedItem, scope: scope,
        onSyncFailures: onSyncFailures, isLeavingReader: true) : nil
    refreshProgress()
    return job
  }

  @discardableResult public func onReaderNextRequested(
    stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater, scope: TaskScope,
    refreshProgress: @escaping ReaderProgressRefresh, onSyncFailures: @escaping PendingSyncFailureReporter
  ) -> Task<Void, Error>? {
    refreshProgress()
    let state = stateProvider()
    guard state.activeReader != nil, state.selectedItemId != nil else { return nil }
    let request = invalidateSelection()
    return completion.resolve(state: state, scope: scope) { [self] current, next in
      guard let next, stillReading(request, current.id, stateProvider()) else { return }
      onItemSelected(
        item: next, updateState: updateState, scope: scope, refreshProgress: refreshProgress,
        onSyncFailures: onSyncFailures, openMode: .StartFromBeginning)
    }
  }

  @discardableResult public func onReaderCompletionRequested(
    stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater, scope: TaskScope,
    refreshProgress: ReaderProgressRefresh
  ) -> Task<Void, Error>? {
    refreshProgress()
    let state = stateProvider()
    guard state.readerCompletionState == nil, state.activeReader != nil, state.selectedItemId != nil else { return nil }
    let request = invalidateSelection()
    return completion.resolve(state: state, scope: scope) { [self] current, next in
      guard stillReading(request, current.id, stateProvider()) else { return }
      updateState {
        var state = $0
        if state.readerCompletionState == nil {
          state.readerCompletionState = .init(itemId: current.id, nextItemId: next?.id)
        }
        return state
      }
    }
  }

  public func dismissReaderCompletion(updateState: AppUiStateUpdater) {
    invalidateSelection()
    updateState {
      var state = $0
      state.readerCompletionState = nil
      return state
    }
  }

  @discardableResult public func startReaderCompletionNextItem(
    stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater, scope: TaskScope,
    refreshProgress: @escaping ReaderProgressRefresh, onSyncFailures: @escaping PendingSyncFailureReporter
  ) -> Task<Void, Error>? {
    let state = stateProvider()
    guard let finished = state.readerCompletionState, finished.nextItemId != nil,
      stillReading(completionRequest, finished.itemId, state) else { return nil }
    let request = invalidateSelection()
    return completion.start(state: state, scope: scope) { [self] next in
      let latest = stateProvider()
      guard stillReading(request, finished.itemId, latest), latest.readerCompletionState == finished else { return }
      dismissReaderCompletion(updateState: updateState)
      onItemSelected(
        item: next, updateState: updateState, scope: scope, refreshProgress: refreshProgress,
        onSyncFailures: onSyncFailures, openMode: .StartFromBeginning)
    }
  }

  public func refreshProgress(
    scope: TaskScope, stateProvider: @escaping AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    refreshDownloadedRemoteItemIds: @escaping @MainActor @Sendable ([ReadableItem]) -> Void
  ) {
    progress.refresh(
      scope: scope, stateProvider: stateProvider, updateState: updateState,
      refreshDownloadedRemoteItemIds: refreshDownloadedRemoteItemIds)
  }

  @discardableResult public func observeDirtyProgress(
    scope: TaskScope, catalogItemsProvider: @escaping @MainActor @Sendable () -> [ReadableItem],
    stateProvider: @escaping AppUiStateProvider, onSyncFailures: @escaping PendingSyncFailureReporter,
    onPendingRemoteSyncSummaryChanged: @escaping PendingSummaryReporter
  ) -> Task<Void, Error> {
    pending.observeDirtyProgress(
      scope: scope, catalogItemsProvider: catalogItemsProvider, stateProvider: stateProvider,
      onSyncFailures: onSyncFailures, onPendingRemoteSyncSummaryChanged: onPendingRemoteSyncSummaryChanged)
  }

  @discardableResult public func flushPendingProgress(
    catalogItems: [ReadableItem], selectedItem: ReadableItem?, scope: TaskScope,
    onSyncFailures: @escaping PendingSyncFailureReporter
  ) -> Task<Void, Error> {
    pending.flushPendingProgress(
      catalogItems: catalogItems, selectedItem: selectedItem, scope: scope, onSyncFailures: onSyncFailures)
  }

  public func recordRemoteSyncAttempt(
    attemptedSourceTypes: ModelOrderedSet<SourceType>, failures: [SourceProgressSyncFailure],
    attemptedItems: [ReadableItem] = []
  ) async throws {
    try await pending.recordRemoteSyncAttempt(
      attemptedSourceTypes: attemptedSourceTypes, failures: failures, attemptedItems: attemptedItems)
  }
}
