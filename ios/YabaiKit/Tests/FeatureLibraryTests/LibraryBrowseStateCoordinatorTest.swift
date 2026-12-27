import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryBrowseStateCoordinatorTest {
  @Test func repeatReversesAndChangingModeResetsOnlyThatSource() {
    let coordinator = LibraryBrowseStateCoordinator(preferencesStore: FakeLibraryBrowsePreferencesStore())
    var state = LibraryBrowseState(sortReversedBySource: [.LOCAL: true])
    state = coordinator.updateSortMode(currentState: state, selectedSource: .KAVITA, sortMode: .LAST_READ)
    #expect(state.sortReversedBySource[.KAVITA] == true)
    state = coordinator.updateSortMode(currentState: state, selectedSource: .KAVITA, sortMode: .TITLE)
    #expect(state.sortReversedBySource == [.LOCAL: true])
    for expected in [true, false] {
      state = coordinator.updateSortMode(currentState: state, selectedSource: .KAVITA, sortMode: .TITLE)
      #expect((state.sortReversedBySource[.KAVITA] ?? false) == expected)
    }
  }

  @Test("restore state loads persisted filters and sort modes") func restore() {
    let store = FakeLibraryBrowsePreferencesStore(
      initialPreferences: LibraryBrowsePreferences(
        filtersBySource: [.LOCAL: LibraryFilterState(formats: [.EPUB])],
        sortsBySource: [.LOCAL: .TITLE], filterPanelsBySource: [.GRIMMORY: [.Format, .Tag]],
        gridCellSizeDp: 140, fadeReadItems: true))
    let state = LibraryBrowseStateCoordinator(preferencesStore: store).restoreState(
      currentSearchQueriesBySource: [.LOCAL: "earthsea"])
    #expect(state.filtersBySource[.LOCAL]?.formats == [.EPUB])
    #expect(state.sortsBySource[.LOCAL] == .TITLE)
    #expect(state.filterPanelsBySource[.GRIMMORY] == [.Format, .Tag])
    #expect(state.searchQueriesBySource[.LOCAL] == "earthsea")
    #expect(state.gridCellSizeDp == 140)
    #expect(state.fadeReadItems)
  }
  @Test("update filters removes empty state for selected source") func clear() {
    let coordinator = LibraryBrowseStateCoordinator(
      preferencesStore: FakeLibraryBrowsePreferencesStore())
    let initial = LibraryBrowseState(filtersBySource: [.KAVITA: LibraryFilterState(formats: [.CBZ])]
    )
    #expect(
      coordinator.clearFilters(currentState: initial, selectedSource: .KAVITA).filtersBySource[
        .KAVITA] == nil)
  }
  @Test("update sort mode does not store default sort explicitly") func defaultSort() {
    let coordinator = LibraryBrowseStateCoordinator(
      preferencesStore: FakeLibraryBrowsePreferencesStore())
    let initial = LibraryBrowseState(sortsBySource: [.LOCAL: .TITLE])
    #expect(
      coordinator.updateSortMode(
        currentState: initial, selectedSource: .LOCAL, sortMode: defaultLibrarySortMode
      ).sortsBySource[.LOCAL] == nil)
  }
  @Test("update grid cell size normalizes unsupported values") func gridSize() {
    let coordinator = LibraryBrowseStateCoordinator(
      preferencesStore: FakeLibraryBrowsePreferencesStore())
    #expect(
      coordinator.updateGridCellSizeDp(currentState: LibraryBrowseState(), gridCellSizeDp: 149)
        .gridCellSizeDp == 140)
  }
  @Test("update filter panels clears filters for hidden panels") func hiddenFilters() {
    let coordinator = LibraryBrowseStateCoordinator(
      preferencesStore: FakeLibraryBrowsePreferencesStore())
    let initial = LibraryBrowseState(filtersBySource: [
      .GRIMMORY: LibraryFilterState(
        authors: ["Ursula K. Le Guin"], series: ["Earthsea"], tags: ["Wizard School"])
    ])
    let state = coordinator.updateFilterPanels(
      currentState: initial, selectedSource: .GRIMMORY, panels: [.Format, .Author])
    #expect(state.filtersBySource[.GRIMMORY] == LibraryFilterState(authors: ["Ursula K. Le Guin"]))
  }
  @Test("persist delegates filters and sort mode to preferences store") func persist() async throws
  {
    let store = FakeLibraryBrowsePreferencesStore()
    let coordinator = LibraryBrowseStateCoordinator(preferencesStore: store)
    let filters = LibraryFilterState(formats: [.EPUB])
    let panels: [LibraryFilterPanel] = [.Format, .Tag]
    try await coordinator.persistFilters(sourceType: .LOCAL, filters: filters)
    try await coordinator.persistSortMode(sourceType: .LOCAL, sortMode: .TITLE)
    try await coordinator.persistFilterPanels(sourceType: .GRIMMORY, panels: panels)
    try await coordinator.persistGridCellSizeDp(gridCellSizeDp: 140)
    try await coordinator.persistFadeReadItems(fadeReadItems: true)
    let value = store.preferencesFlow.value
    #expect(value.filtersBySource[.LOCAL] == filters)
    #expect(value.sortsBySource[.LOCAL] == .TITLE)
    #expect(value.filterPanelsBySource[.GRIMMORY] == panels)
    #expect(value.gridCellSizeDp == 140)
    #expect(value.fadeReadItems)
  }
}
final class FakeLibraryBrowsePreferencesStore: LibraryBrowsePreferencesStore {
  let preferencesFlow: CurrentValueFlow<LibraryBrowsePreferences>
  init(initialPreferences: LibraryBrowsePreferences = LibraryBrowsePreferences()) {
    preferencesFlow = CurrentValueFlow(initialPreferences)
  }
  func setFilters(sourceType: SourceType, filters: LibraryFilterState) async throws {
    preferencesFlow.update {
      $0.filtersBySource = $0.filtersBySource.updatedFilters(
        sourceType: sourceType, filters: filters)
    }
  }
  func setSortMode(sourceType: SourceType, sortMode: LibrarySortMode, reversed: Bool) async throws {
    preferencesFlow.update {
      $0.sortReversedBySource[sourceType] = reversed ? true : nil
      $0.sortsBySource = $0.sortsBySource.updatedSortMode(
        sourceType: sourceType, sortMode: sortMode)
    }
  }
  func setFilterPanels(sourceType: SourceType, panels: [LibraryFilterPanel]) async throws {
    preferencesFlow.update {
      $0.filterPanelsBySource = $0.filterPanelsBySource.updatedFilterPanels(
        sourceType: sourceType, panels: panels)
    }
  }
  func setGridCellSizeDp(gridCellSizeDp: Int) async throws {
    preferencesFlow.update {
      $0.gridCellSizeDp = sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp)
    }
  }
  func setSeriesUnreadFirst(_ unreadFirst: Bool) async throws {
    preferencesFlow.update { $0.seriesUnreadFirst = unreadFirst }
  }
  func setFadeReadItems(fadeReadItems: Bool) async throws {
    preferencesFlow.update { $0.fadeReadItems = fadeReadItems }
  }
}

extension LibraryBrowseStateCoordinatorTest {
  @Test func hidingStatusKeepsHeadingView() {
    let coordinator = LibraryBrowseStateCoordinator(preferencesStore: FakeLibraryBrowsePreferencesStore())
    func hide(_ filters: LibraryFilterState) -> LibraryFilterState? {
      coordinator.updateFilterPanels(currentState: .init(filtersBySource: [.GRIMMORY: filters]),
                                     selectedSource: .GRIMMORY, panels: [.Format]).filtersBySource[.GRIMMORY]
    }
    let view = LibraryFilterState(readingStatuses: [.IN_PROGRESS])
    #expect(hide(view.copy { $0.authors = ["Ursula K. Le Guin"] }) == view)
    #expect(hide(.init(readingStatuses: [.FINISHED])) == nil)
  }
}
