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
  private let refresh = AppCatalogAvailabilityRefresh()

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

  @discardableResult public func observeCatalog(
    scope: TaskScope, stateProvider: @escaping AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater
  ) -> Task<Void, Error> {
    let flow = snapshots.observe(scope: scope)
    return scope.launch { [self] in
      for try await snapshot in flow {
        try await MainActor.run {
          try Task.checkCancellation()
          self.libraries = snapshot.libraries
          self.catalog = snapshot.catalogItems
          let merge = AppCatalogSnapshotMerge(snapshot)
          self.covers.removeMissingItems(
            activeItemIds: ModelStringSet(snapshot.items.lazy.map(\.id)))
          updateState(merge.apply)
          self.refreshDownloadedRemoteItemIdsAsync(
            scope: scope, stateProvider: stateProvider, updateState: updateState,
            items: snapshot.items)
        }
      }
      try Task.checkCancellation()
    }
  }

  public func refreshDownloadedRemoteItemIdsAsync(
    scope: TaskScope, stateProvider: AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater, items: [ReadableItem]
  ) {
    refresh.start(scope: scope, assembler: assembler, updateState: updateState, items: items)
  }
}
