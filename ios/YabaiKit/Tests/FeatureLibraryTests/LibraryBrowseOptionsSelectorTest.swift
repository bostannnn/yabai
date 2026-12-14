import CoreModel
import Testing
@testable import FeatureLibrary

@MainActor struct LibraryBrowseOptionsSelectorTest {
  @Test func browseMenuShowsAndUpdatesGridCellSize() {
    var selected = defaultLibraryGridCellSizeDp
    let state = LibraryBrowseControlsState(sortMode: .LAST_READ, onGridCellSizeDpChanged: { selected = $0 })
    #expect(state.label == "Last read")
    // Adaptation: tap opens the phone's half-height sheet, rather than a Compose menu.
    state.open()
    #expect(state.saved.expanded && state.showGridSizeOptions)
    // Adapted for the iPhone default (layout.md).
    #expect(state.coverSize.label == "Small")
    #expect(LibraryGridSizeSliderTag == "library-grid-size-slider")
    state.setCoverSize(position: 0)
    #expect(selected == 70)
    #expect(state.coverSize.label == "Tiny")
    state.setCoverSize(position: 4)
    state.setFadeReadItems(true)
    #expect(state.saved.expanded)
    #expect(state.coverSize.label == "Huge")
    state.dismiss()
    #expect(!state.saved.expanded)
  }
  @Test func addedSortChipIsClearAtSmallAndSelectedAtLarge() {
    let controls = LibraryBrowseControlsState(sortMode: defaultLibrarySortMode)
    #expect(controls.coverSize == .Small)
    #expect(!controls.selected)
    let large = LibraryBrowseControlsState(sortMode: defaultLibrarySortMode, gridCellSizeDp: 176)
    #expect(large.selected)
  }
  @Test func browseMenuShowsIssueCountSortWhenAvailable() {
    var selected = LibrarySortMode.LAST_READ
    let state = LibraryBrowseControlsState(sortMode: selected, availableSortModes: [.LAST_READ, .ISSUE_COUNT], onSortModeChanged: { selected = $0 })
    #expect(state.label == "Last read")
    // Adaptation: open the half-height sheet through its owner instead of clicking a menu.
    state.open()
    #expect(state.optionSections.flatMap(\.options).contains { $0.label == "Number of issues" })
    state.select(sectionID: "sort", optionID: LibrarySortMode.ISSUE_COUNT.rawValue)
    #expect(selected == .ISSUE_COUNT)
  }
  @Test func browseMenuShowsLockedSortLabel() {
    var selected = LibrarySortMode.LAST_READ
    let state = LibraryBrowseControlsState(sortMode: selected, lockedSortLabel: "Manual order", onSortModeChanged: { selected = $0 })
    #expect(state.label == "Order")
    // Adaptation: open the half-height sheet through its owner instead of clicking a menu.
    state.open()
    #expect(state.lockedOption?.label == "Manual order")
    #expect(selected == .LAST_READ)
  }
  @Test func browseMenuTogglesFadeReadItems() {
    var fade = false
    let state = LibraryBrowseControlsState(sortMode: .LAST_READ, onFadeReadItemsChanged: { fade = $0 })
    #expect(state.label == "Last read")
    // Adaptation: open the half-height sheet through its owner instead of clicking a menu.
    state.open()
    #expect(state.fadeReadItemsLabel == "Fade read books")
    state.setFadeReadItems(true)
    #expect(fade)
  }
  @Test func genericBrowseMenuSelectsOptionById() {
    var selected = ""
    let state = LibraryBrowseControlsState(label: "Custom order", selected: false,
      optionSections: [.init(id: "sort", title: "Sort", options: [
        .init(id: "shelf", label: "Custom order", selected: true), .init(id: "title", label: "Title", selected: false)])],
      gridCellSizeDp: defaultLibraryGridCellSizeDp, fadeReadItems: false, showFadeReadItems: false,
      onOptionSelected: { selected = "\($0):\($1)" }, onGridCellSizeDpChanged: { _ in }, onFadeReadItemsChanged: { _ in })
    #expect(state.label == "Custom order")
    // Adaptation: open the half-height sheet through its owner instead of clicking a menu.
    state.open()
    #expect(state.optionSections.first?.options.last?.label == "Title")
    state.select(sectionID: "sort", optionID: "title")
    #expect(selected == "sort:title")
  }
}
