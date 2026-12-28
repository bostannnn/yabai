import CoreCommon
import CoreModel
import DataLocal
import DataRepository
import FeatureReaderCore

@MainActor public final class AppCatalogStateCoordinator {
  private var libraries: [Library]
  private var catalog: [ReadableItem]
  private let local: any LocalDocumentDataSource
  private let assembler: AppLibraryStateAssembler
  private let snapshots: ObserveAppCatalogSnapshotsUseCase
  private let store: any ReaderSessionStore
  private let covers: RemoteCoverController
  let refresh = AppCatalogAvailabilityRefresh()
  private var firstSnapshot = true

  public init(
    libraryRepository: any LibraryRepository, readableItemRepository: any ReadableItemRepository,
    localDocumentRepository: any LocalDocumentDataSource,
    libraryStateAssembler: AppLibraryStateAssembler,
    observeAppCatalogSnapshotsUseCase: ObserveAppCatalogSnapshotsUseCase,
    readerSessionStore: any ReaderSessionStore,
    remoteCoverController: RemoteCoverController
  ) {
    libraries = libraryRepository.getLibraries()
    catalog = readableItemRepository.getItems()
    local = localDocumentRepository
    assembler = libraryStateAssembler
    snapshots = observeAppCatalogSnapshotsUseCase
    store = readerSessionStore
    covers = remoteCoverController
  }

  public func catalogItems() -> [ReadableItem] { catalog }

  // The omitted nullable arguments inherit the current route. Explicit nil clears it.
  public func updateLibraryState(
    currentState: AppUiState, updateState: AppUiStateUpdater, selectedSource: SourceType? = nil
  ) throws {
    try updateLibraryState(
      currentState: currentState, updateState: updateState, selectedSource: selectedSource,
      selectedItemId: currentState.selectedItemId, activeReader: currentState.activeReader)
  }
  public func updateLibraryState(
    currentState: AppUiState, updateState: AppUiStateUpdater, selectedSource: SourceType? = nil,
    selectedItemId: String?
  ) throws {
    try updateLibraryState(
      currentState: currentState, updateState: updateState, selectedSource: selectedSource,
      selectedItemId: selectedItemId, activeReader: currentState.activeReader)
  }
  public func updateLibraryState(
    currentState: AppUiState, updateState: AppUiStateUpdater, selectedSource: SourceType? = nil,
    activeReader: FormatType?
  ) throws {
    try updateLibraryState(
      currentState: currentState, updateState: updateState, selectedSource: selectedSource,
      selectedItemId: currentState.selectedItemId, activeReader: activeReader)
  }
  public func updateLibraryState(
    currentState: AppUiState, updateState: AppUiStateUpdater, selectedSource: SourceType? = nil,
    selectedItemId: String?, activeReader: FormatType?
  ) throws {
    let items = catalog + local.getImportedItems()
    var failure: (any Error)?
    updateState { state in
      var next = state
      next.topLevel = currentState.topLevel
      next.selectedSource = selectedSource ?? currentState.selectedSource
      next.libraries = libraries
      next.replaceCatalogItems(items)
      next.selectedItemId = selectedItemId
      next.activeReader = activeReader
      next.selectedSeriesKeys = retainedSeriesKeys(
        seriesKeys: currentState.selectedSeriesKeys, selectedSource: next.selectedSource,
        items: items, hydratedSources: state.hydratedSources)
      do {
        next.progressByItemId = try assembler.summaries(items, from: store)
      } catch {
        failure = error
        return state
      }
      next.themeMode = currentState.themeMode
      return next
    }
    if let failure { throw failure }
  }

  private func updateAvailability(_ updateState: @escaping AppUiStateUpdater) -> AppUiStateUpdater {
    // Both the pending and completed scan write availability. Keep the merge's Lists
    // identity when only the scan status or its coverage changed.
    { refresh in
      updateState { state in
        let refreshed = refresh(state)
        guard refreshed.locallyAvailableRemoteItemIds == state.locallyAvailableRemoteItemIds else {
          return refreshed
        }
        var next = state
        next.downloadedRemoteItemIds = refreshed.downloadedRemoteItemIds
        next.remoteItemLocalStateItemIds = refreshed.remoteItemLocalStateItemIds
        next.remoteItemLocalAvailabilityScopeIds = refreshed.remoteItemLocalAvailabilityScopeIds
        next.remoteItemLocalStateKnownSourceLibraryScopeIds = refreshed.remoteItemLocalStateKnownSourceLibraryScopeIds
        next.isRemoteItemLocalStateKnown = refreshed.isRemoteItemLocalStateKnown
        next.isRemoteItemLocalStateRefreshing = refreshed.isRemoteItemLocalStateRefreshing
        return next
      }
    }
  }

  @discardableResult public func observeCatalog(
    scope: TaskScope, stateProvider: @escaping AppUiStateProvider,
    recompute: AppLibraryStateRecomputeCoordinator? = nil,
    updateState: @escaping AppUiStateUpdater
  ) -> Task<Void, Error> {
    let flow = snapshots.observe(scope: scope)
    let computer = recompute?.computer
    let updateAvailability = updateAvailability(updateState)
    return scope.launch { [self] in
      for try await snapshot in flow {
        try Task.checkCancellation()
        let merge = AppCatalogSnapshotMerge(snapshot)
        // A libraries-only change keeps the shelves signature but invalidates the
        // source index. Prepare it here even when no shelves worker will run.
        let install = computer?.prepareSourceIndex(
          libraries: merge.snapshot.libraries, items: merge.snapshot.items)
        try await MainActor.run {
          try Task.checkCancellation()
          try self.applyCatalog(merge, install: install, updateState: updateState)
          self.refresh.start(
            scope: scope, assembler: self.assembler, updateState: updateAvailability, remote: merge.remote)
        }
      }
      try Task.checkCancellation()
    }
  }

  func applyCatalog(
    _ read: AppCatalogSnapshotMerge, install: (@MainActor @Sendable () -> Void)? = nil,
    updateState: AppUiStateUpdater
  ) throws {
    let merge = try withCurrentImports(read)
    if sharesCatalogStorage(merge.snapshot.items, read.snapshot.items) { install?() }
    libraries = merge.snapshot.libraries
    catalog = merge.snapshot.catalogItems
    covers.removeMissingItems(activeItemIds: merge.activeItemIds)
    // initialize() installs a quick projection. Preloaded books still need their first
    // full pass for badges and shelves, even if the observation replays those same rows.
    let first = firstSnapshot
    firstSnapshot = false
    updateState { state in
      var next = merge.apply(state)
      if first, !state.libraryHasAllBadges, !next.items.isEmpty, next.itemsIdentity === state.itemsIdentity {
        next.replaceCatalogItems(merge.snapshot.items)
      }
      return next
    }
  }

  /// An import or a removal publishes its own list at once (`updateLibraryState`), so a snapshot read before it
  /// can arrive after it. Such a snapshot keeps its remote half and takes the books on the device as they are now.
  private func withCurrentImports(_ merge: AppCatalogSnapshotMerge) throws -> AppCatalogSnapshotMerge {
    let imports = local.importedItemsFlow.value
    if merge.snapshot.importedItems.elementsEqual(imports) { return merge }
    return merge.withImports(imports, progress: try assembler.summaries(imports, from: store))
  }

  public func refreshDownloadedRemoteItemIdsAsync(
    scope: TaskScope, stateProvider: AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater, items: [ReadableItem]
  ) {
    refresh.start(scope: scope, assembler: assembler, updateState: updateAvailability(updateState))
  }
}
