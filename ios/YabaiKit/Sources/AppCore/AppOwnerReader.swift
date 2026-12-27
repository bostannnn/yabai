import CoreCommon
import CoreModel
import FeatureReaderComics

@MainActor struct AppOwnerReader {
  let services: AppStateServices
  let state: AppStatePublication
  private var sync: AppOwnerSync { .init(services: services, state: state) }

  var selection: ListItemSelection {
    services.reader.listItemSelection(
      update: state.update, scope: state.scope, refresh: sync.refresh, failures: sync.failures)
  }

  func back() async throws {
    let current = state.uiState
    if current.activeReader != nil, current.selectedItem != nil {
      // The next-book lookup can finish while the page cache is trimming.
      services.reader.dismissReaderCompletion(updateState: state.update)
      try await services.pageCache.trimReaderMemoryCaches(
        request: .dropPreviewsAndDistantPages(try retention(current)))
      try Task.checkCancellation()
      guard !state.scope.isCancelled, current.selectedItemId.map(textKey) == state.uiState.selectedItemId.map(textKey),
            current.activeReader == state.uiState.activeReader else { return }
    }
    services.reader.onBackPressed(
      stateProvider: state.provider, updateState: state.update, scope: state.scope,
      catalogItemsProvider: services.catalog.catalogItems, refreshProgress: sync.refresh,
      onSyncFailures: sync.failures)
  }

  func next() {
    services.reader.onReaderNextRequested(
      stateProvider: state.provider, updateState: state.update, scope: state.scope,
      refreshProgress: sync.refresh, onSyncFailures: sync.failures)
  }

  func complete() {
    services.reader.onReaderCompletionRequested(
      stateProvider: state.provider, updateState: state.update, scope: state.scope,
      refreshProgress: sync.refresh)
  }

  func startNext() {
    services.reader.startReaderCompletionNextItem(
      stateProvider: state.provider, updateState: state.update, scope: state.scope,
      refreshProgress: sync.refresh, onSyncFailures: sync.failures)
  }

  func stop() async throws {
    state.saveRoute()
    sync.flush()
    services.sessions.requestFlushPendingWrites()
    try await services.pageCache.clearReaderMemoryCaches()
  }

  func trim(_ pressure: ReaderMemoryPressure) async throws {
    let request = readerMemoryTrimRequest(for: pressure, retention: try retention(state.uiState))
    try await services.pageCache.trimReaderMemoryCaches(request: request)
  }

  private func retention(_ current: AppUiState) throws -> ReaderPageCacheRetention? {
    guard current.activeReader != nil, let item = current.selectedItem else { return nil }
    return try readerPageCacheRetentionFor(
      item: item, pages: services.pages.getPages(item: item),
      currentPageIndex: services.comicProgress.loadPage(item: item))
  }
}
