import CoreCommon
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureSettings
import Foundation
import Observation
import YabaiUI

/// The caller supplies a dedicated scope. Application stores outlive it.
@MainActor @Observable public final class AppViewModel: ListLibraryActions {
  private let services: AppStateServices
  private let scope: TaskScope
  private let state: AppStatePublication
  private let books: AppOwnerBooks
  private let reader: AppOwnerReader
  private let library: AppOwnerLibrary
  private let sync: AppOwnerSync
  @ObservationIgnored private var started = false

  package var routeState: AppUiState { state.routeState }
  public var uiState: AppUiState { state.uiState }
  public var downloadsSnapshot: DownloadEntriesSnapshot { state.downloadsSnapshot }
  public var isDownloadsSheetVisible: Bool { state.isDownloadsSheetVisible }
  public var toasts: AppToastState { services.toasts }
  public var comicPageSource: any ComicPageSource { services.pages }
  public var comicReaderProgressStore: any ComicReaderProgressStore { services.comicProgress }
  public var comicReaderPreferencesStore: any ComicReaderPreferencesStore { services.comicPreferences }
  public var readerSessionStore: any ReaderSessionStore { services.sessions }
  public var readerFactories: [any ReaderScreenFactory] { services.factories }
  public var readerWorkCoordinator: ReaderWorkCoordinator { services.work }
  public var coverResetGeneration: CoverResetGeneration { services.library.coverResetGeneration }
  public let journalFullSnapshotFlow: AppJournalSnapshots

  public init(services: AppStateServices, scope: TaskScope) throws {
    let state = try AppStatePublication(factory: services.initial, scope: scope)
    self.state = state
    self.services = services
    self.scope = scope
    books = .init(services: services, state: state)
    reader = .init(services: services, state: state)
    library = .init(services: services, state: state)
    sync = .init(services: services, state: state)
    journalFullSnapshotFlow = .init(repository: services.journal, items: state.items.flow, scope: scope)
  }

  public func start() throws {
    guard !started, !scope.isCancelled else { return }
    try Task.checkCancellation()
    started = true
    try AppOwnerStartup(services: services, state: state).start()
  }

  public func onCleared() { scope.cancel() }
  deinit { scope.cancel() }

  public func libraryGridPagingData(
    source: SourceType, sortMode: LibrarySortMode, filters: LibraryFilterState
  ) -> LibraryGridPagingWindow {
    services.pagingCache.pagingData(source: source, sortMode: sortMode, filters: filters)
  }
  public func resolvePagedWindowBadges(rootItems: [ReadableItem]) async throws -> LibraryWindowBadges {
    try await library.badges(rootItems)
  }
  public func pagedAlphabetSections(sortMode: LibrarySortMode) -> ModelFlow<[LibraryAlphabetSection]> {
    services.pager.alphabetSections(source: uiState.selectedSource, sortMode: sortMode)
  }

  public func onTopLevelSelected(_ destination: TopLevelDestination) {
    services.reader.onTopLevelSelected(destination: destination, updateState: state.update)
  }
  public func openLibrarySource(_ source: SourceType) {
    services.reader.onLibrarySourceSelected(sourceType: source, updateState: state.update)
  }
  public func onSourceSelected(_ source: SourceType) { openLibrarySource(source) }
  public func moveSourceUp(_ source: SourceType) { library.move(source, .up) }
  public func moveSourceDown(_ source: SourceType) { library.move(source, .down) }
  public func reorderSources(_ sources: [SourceType]) { library.reorder(sources) }
  public func recordConnectedSources(_ sources: ModelOrderedSet<SourceType>) {
    services.initial.navigation.recordConnectedSources(
      currentState: uiState, updateState: state.update, connectedSources: sources)
  }
  public func onLibraryFiltersChanged(_ filters: LibraryFilterState, persist: Bool = true) {
    library.filters(filters, source: uiState.selectedSource, persist: persist)
  }
  public func onLibraryFiltersChanged(_ filters: LibraryFilterState, source: SourceType, persist: Bool = true) {
    library.filters(filters, source: source, persist: persist)
  }
  public func showAllSearchResults(_ query: String) {
    services.browse.showAllSearchResults(currentState: uiState, updateState: state.update, query: query)
  }
  public func onLibrarySearchQueryChanged(_ query: String) {
    services.browse.onLibrarySearchQueryChanged(currentState: uiState, updateState: state.update, query: query)
  }
  public func clearLibraryFilters() { library.clearFilters() }
  public func onLibrarySortModeChanged(_ mode: LibrarySortMode) { library.sort(mode) }
  public func onLibraryGridCellSizeChanged(_ size: Int) {
    services.browse.onLibraryGridCellSizeChanged(updateState: state.update, scope: scope, gridCellSizeDp: size)
  }
  public func onLibraryFadeReadItemsChanged(_ fade: Bool) {
    services.browse.onLibraryFadeReadItemsChanged(updateState: state.update, scope: scope, fadeReadItems: fade)
  }
  public func onLibraryCoverAsPrintedChanged(_ printed: Bool) {
    services.browse.onLibraryCoverAsPrintedChanged(updateState: state.update, scope: scope, coverAsPrinted: printed)
  }
  public func onLibraryFilterPanelsChanged(_ source: SourceType, panels: [LibraryFilterPanel]) {
    library.filterPanels(source, panels)
  }
  package var remoteReaderIssue: RemoteReaderIssue? { services.reader.remoteReaderIssue }

  package func dismissReaderIssue(_ issue: RemoteReaderIssue) {
    guard remoteReaderIssue?.id == issue.id else { return }
    services.reader.opening.invalidateSelection()
  }

  package func retryReaderIssue(_ issue: RemoteReaderIssue) async throws {
    guard remoteReaderIssue?.id == issue.id else { return }
    let source = issue.item.sourceType
    let result = try await services.checks.retrySource(sourceType: source)
    try Task.checkCancellation()
    guard remoteReaderIssue?.id == issue.id, !scope.isCancelled else { return }
    switch result {
    case .online:
      services.reader.onItemSelected(
        item: issue.item, updateState: state.update, scope: scope,
        refreshProgress: sync.refresh, onSyncFailures: sync.failures,
        selectedReaderItem: issue.retained, openMode: issue.mode)
    case .failed(let error) where error is RemoteAuthorizationFailure:
      services.reader.opening.issue = RemoteReaderIssue(
        id: issue.id, item: issue.item, failure: .ServerNotConnected(source),
        retained: issue.retained, mode: issue.mode)
    default: break
    }
  }

  public func onItemSelected(_ item: ReadableItem) { reader.selection(item, nil) }
  package func openListSeries(_ series: ReadableItem) {
    openLibrarySource(series.sourceType)
    onItemSelected(series)
    services.browse.onLibraryFiltersChanged(
      currentState: uiState, updateState: state.clearingListSeriesFilters, scope: scope,
      filters: .init(), sourceType: series.sourceType, persist: false)
  }
  public func onListItemSelected(_ item: ReadableItem, listContext: AppReaderListContext?) {
    reader.selection(item, listContext)
  }
  public func restoreReaderListContext(_ context: AppReaderListContext) {
    state.change { $0.restoreReaderListContext(context) }
  }
  public func onLibraryDirectionSelected(_ libraryId: String, direction: ComicReadingDirection) {
    services.direction.onLibraryDirectionSelected(scope: scope, libraryId: libraryId, direction: direction)
  }
  public func onSeriesDirectionSelected(_ item: ReadableItem, direction: ComicReadingDirection) {
    services.direction.onSeriesDirectionSelected(scope: scope, item: item, direction: direction)
  }
  public func seriesReadingDirectionFor(_ item: ReadableItem) -> ComicReadingDirection? {
    services.direction.effectiveSeriesDirection(item: item, currentPreferences: uiState.comicReadingDirectionPreferences)
  }
  public func onLibraryReaderModeSelected(_ libraryId: String, mode: ComicReaderMode) {
    services.mode.onLibraryModeSelected(scope: scope, libraryId: libraryId, mode: mode)
  }
  public func onSeriesReaderModeSelected(_ item: ReadableItem, mode: ComicReaderMode) {
    services.mode.onSeriesModeSelected(scope: scope, item: item, mode: mode)
  }
  public func seriesReaderModeFor(_ item: ReadableItem) -> ComicReaderMode? {
    services.mode.effectiveSeriesMode(item: item, currentPreferences: uiState.comicReaderModePreferences)
  }
  public func libraryScrollPositionFor(_ key: String) -> LibraryScrollPosition {
    services.reader.libraryScrollPositionFor(contextKey: key)
  }
  public func onLibraryScrollPositionChanged(_ key: String, position: LibraryScrollPosition) {
    services.reader.onLibraryScrollPositionChanged(contextKey: key, position: position)
  }
  public func coverImageUrlFor(_ item: ReadableItem, variant: LibraryCoverImageVariant) -> String? {
    services.library.coverImageUrlFor(item: item, variant: variant)
  }
  public func prepareCoverSource(_ source: SourceType) { services.library.prepareCoverSource(sourceType: source) }
  public func coverPrefetchKeyFor(_ item: ReadableItem, variant: LibraryCoverImageVariant) -> String? {
    services.library.coverPrefetchKeyFor(item: item, variant: variant)
  }
  public func ensureCoverCached(_ item: ReadableItem, variant: LibraryCoverImageVariant) {
    services.library.ensureCoverCached(item: item, variant: variant, scope: scope, onError: { _ in })
  }
  public func onLibraryViewportScrollingChanged(_ scrolling: Bool) {
    services.library.onLibraryViewportScrollingChanged(isScrolling: scrolling)
  }
  public func onBackPressed() async throws { try await reader.back() }
  public func onReaderNextRequested() { reader.next() }
  public func onReaderCompletionRequested() { reader.complete() }
  public func dismissReaderCompletion() { services.reader.dismissReaderCompletion(updateState: state.update) }
  public func startReaderCompletionNextItem() { reader.startNext() }
  public func refreshProgress() { sync.refresh() }
  public func flushPendingRemoteProgress() { sync.flush() }
  public func onAppStopped() async throws { try await reader.stop() }
  public func onTrimMemory(_ pressure: ReaderMemoryPressure) async throws { try await reader.trim(pressure) }
  public func retryPendingRemoteSync() { sync.retry() }
  public func keepGoneUploadsOnDevice() { sync.keepGone() }
  public func dismissProgressSyncNotice(_ id: Int64) {
    services.notices.dismissNotice(noticeId: id, stateProvider: state.provider, updateState: state.update)
  }
  public func onDeleteImportedItem(_ item: ReadableItem) { books.delete(item) }
  public var importingBook: Bool { state.importCount > 0 }
  public func onDocumentImported(_ uri: URL) { books.imported(uri) }
  package func importFromSetup(
    _ uri: URL, finished: @escaping @MainActor @Sendable (Bool) -> Void
  ) -> Task<Void, Error> {
    books.imported(uri, finished: finished)
  }

  public func importPickedBook(_ uri: URL, chooseAgain: @escaping @MainActor @Sendable () -> Void) {
    books.imported(uri, chooseAgain: chooseAgain)
  }
  package func importFromLibrary(
    _ uri: URL, unreadable: @escaping @MainActor @Sendable () -> Void,
    finished: @escaping @MainActor @Sendable (Bool) -> Void
  ) {
    books.imported(uri, unreadable: unreadable, finished: finished)
  }
  func importDocument(_ uri: URL) async throws -> ReadableItem? { try await books.importDocument(uri) }
  func deleteImportedItem(_ item: ReadableItem) async throws -> Bool { try await books.deleteImportedItem(item) }
  public func onDownloadRemoteItem(_ item: ReadableItem) { books.download(item) }
  public func onDownloadRemoteItems(_ items: [ReadableItem]) { books.download(items) }
  public func onKeepDownloaded(_ items: [ReadableItem]) { books.keepDownloaded(items) }
  package func replaceReaderCopy(_ item: ReadableItem) async -> Bool { await books.replaceReaderCopy(item) }
  public func onDownloadAgain(_ item: ReadableItem) { books.downloadAgain(item) }
  public func onDeleteRemoteLocalFile(_ item: ReadableItem) { books.deleteLocalFile(item) }
  public func onSetReadStatus(_ item: ReadableItem, markAsRead: Bool) { books.mark([item], read: markAsRead) }
  public func onSetReadStatus(_ items: [ReadableItem], markAsRead: Bool) { books.mark(items, read: markAsRead) }
  public func showDownloadsSheet() {
    state.clearDownloadNotice()
    state.isDownloadsSheetVisible = true
  }
  public func hideDownloadsSheet() { state.isDownloadsSheetVisible = false }
  public func cancelDownload(_ id: String) { services.downloads.cancelDownload(scope: scope, entryId: id) }
  public func retryDownload(_ id: String) {
    services.downloads.retryDownload(scope: scope, entryId: id, canScheduleSource: services.policy.canScheduleDownload)
  }
  public func removeDownload(_ id: String) { services.downloads.removeDownload(scope: scope, entryId: id) }
  public func clearCompletedDownloads() { services.downloads.clearCompletedDownloads(scope: scope) }
  public func openDownloadedEntry(_ id: String) { books.openDownloadedEntry(id) }
  public func onThemeModeSelected(_ mode: ThemeMode) {
    services.settings.onThemeModeSelected(currentState: uiState, updateState: state.update, scope: scope, themeMode: mode)
  }
  public func saveJournalEntry(_ item: JournalItemRef, rating: Int?, reviewText: String) {
    library.save(item, rating, reviewText)
  }
  public func deleteItemJournal(_ itemId: String) { library.deleteJournal(itemId) }

  public func onServerDisplayNameChanged(_ source: SourceType, displayName: String) throws {
    try services.sources.onServerDisplayNameChanged(source: source, displayName: displayName, updateState: state.update)
  }
  public func onServerBaseUrlChanged(_ source: SourceType, baseUrl: String) throws {
    try services.sources.onServerBaseUrlChanged(source: source, baseUrl: baseUrl, updateState: state.update)
  }
  public func onServerBackupBaseUrlChanged(_ source: SourceType, backupBaseUrl: String) throws {
    try services.sources.onServerBackupBaseUrlChanged(source: source, backupBaseUrl: backupBaseUrl, updateState: state.update)
  }
  public func onServerUsernameChanged(_ source: SourceType, username: String) throws {
    try services.sources.onServerUsernameChanged(source: source, username: username, updateState: state.update)
  }
  public func onServerPasswordChanged(_ source: SourceType, password: String) throws {
    try services.sources.onServerPasswordChanged(source: source, password: password, updateState: state.update)
  }
  public func cancelConnect(_ source: SourceType) throws {
    try services.sources.cancelConnect(source: source, updateState: state.update)
  }
  public func connectServer(_ source: SourceType, completion: @escaping SignInCompletion = { _ in }) throws {
    try services.sources.connectServer(source: source, stateProvider: state.provider, updateState: state.update,
      scope: scope, completion: completion)
  }
  public func retrySelectedSourceConnection() { sync.retrySelected() }
  public func refreshSelectedRemoteLibrary() {
    services.sources.refreshSelectedRemoteLibrary(stateProvider: state.provider, updateState: state.update, scope: scope)
  }
  public func onLibraryShown() { services.autoRefresh.refreshIfDue(state: uiState, refresh: refreshSelectedRemoteLibrary) }
  public func refreshServerLibrary(_ source: SourceType) throws {
    try services.sources.refreshServerLibrary(
      source: source, stateProvider: state.provider, updateState: state.update, scope: scope)
  }
  public func fastSyncServerLibrary(_ source: SourceType) throws {
    try services.sources.fastSyncServerLibrary(
      source: source, stateProvider: state.provider, updateState: state.update, scope: scope)
  }
  public func preloadCovers(_ source: SourceType) throws {
    try services.covers.preloadCovers(
      sourceType: source, stateProvider: state.provider, updateState: state.update, scope: scope)
  }
  public func retryFailedCovers(_ source: SourceType) {
    services.covers.retryFailedCovers(
      sourceType: source, stateProvider: state.provider, updateState: state.update, scope: scope)
  }
  public func cancelCoverPreload(_ source: SourceType) {
    services.covers.cancelPreload(sourceType: source, updateState: state.update)
  }
  public func clearCachedCovers(_ source: SourceType) {
    services.covers.clearCachedCovers(sourceType: source, updateState: state.update, scope: scope)
  }
}
