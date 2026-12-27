import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureReaderCore
import Synchronization
import Testing

private final class RecordingBrowseStore: LibraryBrowsePreferencesStore {
  let preferencesFlow = CurrentValueFlow(
    LibraryBrowsePreferences(gridCellSizeDp: 160, fadeReadItems: true))
  let writes = Mutex<[String]>([])
  let gate = ReaderTestGate()
  func setFilters(sourceType: SourceType, filters: LibraryFilterState) async throws {
    try await gate.wait()
    writes.withLock { $0.append(filters.isEmpty ? "clear" : "filter") }
  }
  func setSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool) async throws {
    writes.withLock { $0.append(sortMode.rawValue) }
  }
  func setFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) async throws {
    writes.withLock { $0.append("panels") }
  }
  func setGridCellSizeDp(gridCellSizeDp: Int) async throws {
    writes.withLock { $0.append(String(gridCellSizeDp)) }
  }
  func setSeriesUnreadFirst(_ unreadFirst: Bool) async throws {
    preferencesFlow.update { $0.seriesUnreadFirst = unreadFirst }
  }
  func setFadeReadItems(fadeReadItems: Bool) async throws { writes.withLock { $0.append("fade") } }
  func setCoverAsPrinted(coverAsPrinted: Bool) async throws {
    writes.withLock { $0.append("cover") }
  }
}

@MainActor struct AppLibraryControllersAddedTest {
  @Test func changingASeriesOrderLeavesTheSourceSortAndDirectionAlone() async throws {
    var ui = AppUiState(selectedSource: .KAVITA)
    ui.selectedSeriesKeys[.KAVITA] = "series"
    ui.librarySortsBySource[.KAVITA] = .TITLE
    ui.librarySortReversedBySource[.KAVITA] = true
    let driver = try LibraryStateDriver(ui, recompute: false)
    let store = RecordingBrowseStore()
    let controller = AppLibraryBrowseController(libraryBrowseStateCoordinator: .init(preferencesStore: store))
    for order in [LibrarySeriesOrder.Number, .UnreadFirst] {
      controller.onLibrarySortModeChanged(currentState: driver.state, updateState: driver.update,
                                           scope: driver.scope, sortMode: order.mode)
      #expect(driver.state.librarySeriesUnreadFirst == (order == .UnreadFirst))
      #expect(driver.state.selectedLibrarySortMode == .TITLE && driver.state.selectedLibrarySortReversed)
      try await driver.drain()
      #expect(store.preferencesFlow.value.seriesUnreadFirst == (order == .UnreadFirst))
    }
    #expect(store.writes.withLock { $0 }.isEmpty)
  }

  @Test func addedBrowseChangesImmediatelyAndWritesChoicesInCallOrder() async throws {
    let d = try LibraryStateDriver(.init(selectedSource: .KAVITA), recompute: false)
    let store = RecordingBrowseStore()
    let browse = AppLibraryBrowseController(
      libraryBrowseStateCoordinator: .init(preferencesStore: store))
    browse.restoreState(updateState: d.update)
    #expect(d.state.libraryGridCellSizeDp == 160)
    #expect(d.state.libraryFadeReadItems)
    let filter = LibraryFilterState(formats: [.EPUB])
    browse.onLibraryFiltersChanged(
      currentState: d.state, updateState: d.update, scope: d.scope, filters: filter,
      sourceType: .GRIMMORY, persist: false)
    #expect(d.state.libraryFiltersBySource[.GRIMMORY] == filter)
    browse.onLibraryFiltersChanged(
      currentState: d.state, updateState: d.update, scope: d.scope, filters: filter)
    #expect(d.state.selectedLibraryFilters == filter)
    browse.onLibrarySearchQueryChanged(currentState: d.state, updateState: d.update, query: "Akira")
    #expect(d.state.selectedLibrarySearchQuery == "Akira")
    browse.clearLibraryFilters(currentState: d.state, updateState: d.update, scope: d.scope)
    #expect(d.state.selectedLibraryFilters.isEmpty)
    browse.onLibrarySortModeChanged(
      currentState: d.state, updateState: d.update, scope: d.scope, sortMode: .TITLE)
    #expect(d.state.selectedLibrarySortMode == .TITLE)
    browse.onLibraryFilterPanelsChanged(
      currentState: d.state, updateState: d.update, scope: d.scope, sourceType: .KAVITA, panels: [])
    browse.onLibraryGridCellSizeChanged(updateState: d.update, scope: d.scope, gridCellSizeDp: 999)
    let size = sanitizeLibraryGridCellSizeDp(value: 999)
    #expect(d.state.libraryGridCellSizeDp == size)
    browse.onLibraryFadeReadItemsChanged(
      updateState: d.update, scope: d.scope, fadeReadItems: false)
    browse.onLibraryCoverAsPrintedChanged(
      updateState: d.update, scope: d.scope, coverAsPrinted: true)
    #expect(!d.state.libraryFadeReadItems)
    #expect(d.state.libraryCoverAsPrinted)
    #expect(store.writes.withLock { $0 }.isEmpty)
    store.gate.open()
    try await d.drain()
    #expect(
      store.writes.withLock { $0 } == [
        "filter", "clear", "TITLE", "clear", "panels", String(size), "fade", "cover",
      ])
  }

  @Test func addedReadStatusCountsOnlyAppliedChangesAndIgnoresSeriesContainers() async throws {
    let reader = try ReaderPersistenceHarness()
    let controller = AppLibraryReadStatusController(
      applyReadStatusChangeUseCase: .init(
        progressSyncStore: ReaderSessionProgressStoreAdapter(readerSessionStore: reader.store)))
    let roots = try deriveSeriesGrouping(
      sourceType: .KAVITA, items: [akiraIssue(1), akiraIssue(2)]
    ).rootItems
    let series = try #require(roots.first { $0.isSeriesContainer() })
    var callbacks: [Int] = []
    try await controller.setReadStatus(items: [series], markAsRead: true) { callbacks.append($0) }
    #expect(callbacks.isEmpty)
    try await controller.setReadStatus(
      items: [grimmoryBook, series, importedBook], markAsRead: true
    ) { callbacks.append($0) }
    #expect(callbacks == [2])
    #expect(reader.store.getProgress(item: grimmoryBook)?.isFinished == true)
    #expect(reader.store.getProgress(item: importedBook)?.isFinished == true)
    #expect(reader.store.getProgress(item: series) == nil)
    try await controller.setReadStatus(items: [grimmoryBook], markAsRead: false) {
      callbacks.append($0)
    }
    #expect(callbacks == [2, 1])
    #expect(reader.store.getProgress(item: grimmoryBook)?.isExplicitUnreadReset == true)
    try await reader.drain()
  }
}
