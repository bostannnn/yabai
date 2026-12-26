import CoreModel
import Foundation
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryScreens2AddedTests {
  @Test func reversedRailUsesRecomputedOrderAndOffsets() throws {
    let books = ["Alpha", "Zoom", "Beta"].map { title in
      screenItem().copy { $0.title = title; $0.id = title; $0.sourceType = .LOCAL }
    }
    let computer = LibraryDerivedStateComputer()
    var request = LibraryDerivedStateInput(selectedSource: .LOCAL, libraries: [], items: books,
                                           selectedLibrarySortMode: .TITLE)
    let natural = try computer.compute(request)
    request.selectedLibrarySortReversed = true
    let result = try computer.compute(request)
    #expect(natural.libraryBrowseContextKey != result.libraryBrowseContextKey)
    #expect(result.visibleItems.map(\.title) == ["Zoom", "Beta", "Alpha"])
    var input = LibraryScreenInput(source: .LOCAL, browseContextKey: result.libraryBrowseContextKey, items: result.visibleItems)
    input.sortMode = .TITLE
    input.sortReversed = true
    let screen = LibraryScreenState(input: input)
    #expect(screen.letters == ["Z", "B", "A"])
    screen.jump(to: "A")
    #expect(screen.scrollCommand?.position.index == screen.leadingCount + 2)
    #expect(screen.browseControls.catalogOrder?.description == "Z to A")
  }

  @Test func added_heading_count_labels_and_applied_row_order_tap_remove_empty() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "filters", items: [screenItem()])
    input.filterPanels = [.ReadingStatus, .Format, .Author]
    input.filters = .init(formats: [.EPUB], readingStatuses: [.FINISHED, .IN_PROGRESS], authors: ["Mira", "Ines"])
    var changed = LibraryFilterState()
    var callbacks = LibraryScreenCallbacks(); callbacks.onFilterStateChanged = { changed = $0 }
    let state = LibraryScreenState(input: input, callbacks: callbacks)
    #expect(state.appliedFilterCount == 5 && state.filtersEnabled)
    #expect(state.appliedFilterValues.map(\.label) == ["In progress", "Finished", "EPUB", "Ines", "Mira"])
    state.tapAppliedFilter(at: 3)
    #expect(state.saved.isFilterSheetOpen && state.saved.openFilterPanel == LibraryFilterPanel.Author.rawValue)
    state.removeAppliedFilter(at: 3)
    #expect(changed.authors == ["Mira"] && changed.formats == [.EPUB])
    state.removeAppliedFilter(at: -1)
    #expect(changed.authors == ["Mira"])
    let sort = LibraryBrowseControlsState(sortMode: .TITLE)
    #expect(sort.label == "Title")
    sort.updateSort(sortMode: .TITLE, showSortOptions: true, availableSortModes: [], lockedSortLabel: "Manual order")
    #expect(sort.label == "Order" && sort.lockedOption?.label == "Manual order")
    let empty = LibraryScreenState(input: .init(source: .LOCAL, browseContextKey: "empty", items: []))
    #expect(empty.appliedFilterValues.isEmpty && empty.appliedFilterCount == 0)
  }
  @Test func added_filter_panel_request_and_section_navigation_stack() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "request", items: [])
    input.filterPanelRequest = 2
    let screen = LibraryScreenState(input: input)
    #expect(screen.saved.isFilterSheetOpen)
    let state = LibraryFilterSheetState(panels: [.Format, .Genre, .Author, .Pages], shownCount: 72, totalCount: 1474, initialPanel: .Format)
    #expect(state.page == nil && state.saved.overviewSection == "Format")
    #expect(state.subtitle == "Showing 72 of 1,474")
    state.open(at: .Genre, request: 2)
    #expect(state.page == .Genre)
    state.push(.Author)
    #expect(state.saved.pages == ["Genre", "Author"])
    state.back(); #expect(state.page == .Genre)
    state.back(); #expect(state.page == nil)
    state.open(at: .Author, request: 2) // Same request is consumed once.
    #expect(state.page == nil)
    state.open(at: .Author, request: 3); #expect(state.page == .Author)
  }
  @Test func added_find_grouped_matches_and_letter_destination_reuse_models() {
    let facets = LibraryFilterFacets(authors: ["Ruth Amari", "Lena Aster", "Tomas Ellery"], genres: ["Amusement", "Mystery"])
    let state = LibraryFilterSheetState(panels: [.Genre, .Author], facets: facets, shownCount: 5)
    state.setFindQuery("am")
    #expect(state.findGroups.map(\.panel) == [.Genre, .Author])
    #expect(state.findGroups.flatMap(\.matches).map(\.label) == ["Amusement", "Ruth Amari"])
    state.push(.Author)
    #expect(libraryFacetLetterStarts(state.facetGroups)["E"] != nil)
    state.setFacetQuery("ast")
    #expect(state.facetGroups.flatMap(\.values).map(\.label) == ["Lena Aster"])
    state.back(); #expect(state.saved.findQuery == "am" && state.saved.facetQuery.isEmpty)
  }
  @Test func preparedRowsRetainOrderAndCountsAcrossQueriesPicksAndCatalogChanges() async throws {
    let panels: [LibraryFilterPanel] = [.Author, .Library, .Genre]
    var facets = LibraryFilterFacets(libraries: ["1", "2"], authors: ["Ruth Amari", "Lena Aster", "Tomas Ellery"],
                                     genres: ["Amusement", "ARCHIVE", "Archive"],
                                     counts: .init(authors: ["ruth amari": 1, "lena aster": 3]))
    let state = LibraryFilterSheetState(panels: panels, facets: facets, libraryTitlesById: ["1": "Archive", "2": "Archive"],
                                        shownCount: 6)
    for pass in 0...2 {
      if pass == 1 { state.toggle(.Author, value: "Ruth Amari") }
      if pass == 2 {
        facets.authors = ["Arthur Good", "Lena Aster"]
        facets.counts.authors = ["lena aster": 1, "arthur good": 2]
        state.update(panels: panels, filters: state.filters, facets: facets, libraryTitlesById: ["1": "Archive", "2": "Arts"],
                     shownCount: 1, totalCount: 6)
      }
      for query in ["a", "Am", "zz", ""] {
        state.setFindQuery(query)
        await state.prepareFacets()
        #expect(state.prepared?.found == state.findGroups)
      }
      for panel in panels {
        state.push(panel)
        for query in ["", "a", "zz", ""] {
          state.setFacetQuery(query)
          await state.prepareFacets()
          let data = try #require(state.prepared?.rows)
          #expect(data.rows.compactMap(\.value) == state.facetGroups.flatMap(\.values))
          for row in data.rows.dropFirst() { #expect(data.groupByID[row.id] == row.group) }
        }
        state.back()
      }
    }
  }

  @Test func picksKeepTheRailAndReturnToTheSameOverviewSection() {
    let names = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { String($0) + " story" }
    let facets = LibraryFilterFacets(genres: names)
    let state = LibraryFilterSheetState(panels: [.Genre, .Pages], facets: facets, shownCount: names.count)
    state.saved.overviewSection = "Genre"
    state.push(.Genre)
    #expect(state.facetSearchPlaceholder == "Find a genre")
    func data() -> (groups: [LibraryFacetPageGroup], letters: [String]) {
      libraryFacetPageData(panel: .Genre, state: state.filters, facets: facets, libraryTitlesById: [:])
    }
    let before = data()
    state.toggle(.Genre, value: "A story")
    let picked = data()
    #expect(picked.letters == before.letters)
    #expect(picked.groups.first?.title == "Selected")
    #expect(picked.groups.first?.values.first?.value == "A story")
    #expect(libraryFacetLetterStarts(picked.groups)["B"] == 3)
    state.toggle(.Genre, value: "A story")
    #expect(data().groups == before.groups)
    state.back()
    #expect(state.page == nil && state.saved.overviewSection == "Genre")
  }

  @Test func lengthDoneCommitsTheFocusedNumberOnceAndClearKeepsOtherPicks() {
    var changes: [LibraryFilterState] = []
    let state = LibraryFilterSheetState(panels: [.Genre, .Pages], filters: .init(genres: ["History"]),
      shownCount: 2, initialPanel: .Pages, onFilterStateChanged: { changes.append($0) })
    #expect(state.title == "Length")
    state.pagesState.focus(true, upper: false)
    state.pagesState.setText("999", upper: false)
    #expect(changes.isEmpty)
    state.back()
    state.pagesState.focus(false, upper: false)
    #expect(state.page == nil && changes.count == 1 && changes.first?.pages?.min == 999)
    state.push(.Pages)
    state.clearPage()
    #expect(state.filters.pages == nil && state.filters.genres == ["History"])
  }

  @Test func added_clear_show_save_and_exact_pages() {
    var cleared = 0; var closed = 0; var saved = 0
    let state = LibraryFilterSheetState(panels: [.Genre, .Pages], filters: .init(genres: ["Mystery"]), shownCount: 1,
      onClearFilters: { cleared += 1 }, onDismiss: { closed += 1 }, onSaveAsList: { saved += 1 })
    #expect(state.anyApplied && state.showLabel == "Show 1 book")
    state.clearAll(); #expect(cleared == 1 && state.filters.isEmpty && !state.anyApplied)
    state.push(.Pages); #expect(state.page == .Pages)
    state.back(); #expect(state.page == nil)
    state.saveAsList(); #expect(saved == 1 && closed == 1 && !state.isPresented)
    state.showBooks(); #expect(closed == 1)
    let show = LibraryFilterSheetState(panels: [], shownCount: 72, onDismiss: { closed += 1 })
    show.showBooks(); #expect(!show.isPresented && closed == 2)
  }
  @Test func added_page_clear_preserves_other_panels_and_list_mode_callbacks() {
    var changed = LibraryFilterState(); var primary = 0; var cancelled = 0
    let state = LibraryFilterSheetState(panels: [.Genre, .Author], filters: .init(authors: ["A"], genres: ["Drama"]), shownCount: 12,
      initialPanel: .Genre, listMode: .init(title: "Edit list", primaryLabel: "Save", countBefore: 20,
        onPrimary: { primary += 1 }, onCancel: { cancelled += 1 }), onFilterStateChanged: { changed = $0 })
    state.clearPage(); #expect(changed.genres.isEmpty && changed.authors == ["A"])
    state.back(); #expect(state.title == "Edit list" && state.subtitle == "12 match now · 20 before")
    state.listMode?.onPrimary(); state.listMode?.onCancel()
    #expect(primary == 1 && cancelled == 1)
  }
  @Test func lengthAdjustsBothHandlesByStopsAndAnnouncesPages() {
    let owner = LibraryFilterSheetState(panels: [.Pages], facets: .init(pages: .init(unknown: 4)), shownCount: 32)
    let pages = owner.pagesState
    let slider = LibraryPagesFilterSection(state: pages).slider
    #expect(slider.description(upper: false) == "Any" && slider.description(upper: true) == "Any")
    slider.adjust(increasing: true, upper: false)
    #expect(owner.filters.pages?.min == 10 && slider.description(upper: false) == "10 pages")
    slider.adjust(increasing: false, upper: true)
    #expect(owner.filters.pages?.max == 750 && slider.description(upper: true) == "750 pages")
    slider.adjust(increasing: false, upper: false)
    slider.adjust(increasing: true, upper: true)
    #expect(owner.filters.pages == nil && pages.dragPositions == nil)
    owner.apply(.init(pages: .init(min: 95, max: 310)))
    slider.adjust(increasing: true, upper: false)
    slider.adjust(increasing: false, upper: true)
    #expect(owner.filters.pages == .init(min: 100, max: 300))
    #expect(pages.unknownLabel == "Include unknown length, 4 books have no page count")
    pages.setIncludeUnknown(true)
    #expect(owner.filters.pages?.includeUnknown == true)
    pages.setIncludeUnknown(false)
    #expect(owner.filters.pages?.includeUnknown == false)
  }

  @Test func interruptingLengthDragRestoresBothFieldsAndTheAppliedHandles() throws {
    let owner = LibraryFilterSheetState(panels: [.Pages], shownCount: 32, initialPanel: .Pages)
    let pages = owner.pagesState
    let slider = LibraryPagesFilterSection(state: pages).slider
    try pages.drag(7...15)
    #expect(pages.fromText == "100")
    slider.cancelDrag()
    #expect(pages.positions == 0...15 && pages.fromText.isEmpty && pages.dragPositions == nil)
    owner.apply(.init(pages: .init(min: 75, max: 500)))
    try pages.drag(6...9)
    slider.cancelDrag()
    owner.back()
    owner.push(.Pages)
    #expect(pages.positions == 6...13 && pages.toText == "500" && pages.fromText == "75")
    #expect(owner.filters.pages == .init(min: 75, max: 500))
  }

  @Test func added_pages_text_focus_slider_and_unknown_commit_only_on_release() throws {
    var changes: [LibraryPageRange?] = []
    let state = LibraryPagesFilterState(range: .init(min: 20, max: 100), histogram: .init(unknown: 4), onRangeChanged: { changes.append($0) })
    state.focus(true, upper: false); state.setText("2a50", upper: false)
    #expect(state.fromText == "250" && changes.isEmpty)
    state.focus(false, upper: false)
    #expect(changes.last! == libraryPageRange(min: 250, max: 100, includeUnknown: false))
    state.update(range: .init(min: 20, max: 100), histogram: .init(unknown: 4))
    state.setIncludeUnknown(true); #expect(changes.last??.includeUnknown == true)
    let before = changes.count
    try state.drag(0...Float(LibraryPagePositionEnd))
    #expect(changes.count == before)
    try state.finishDrag(); #expect(changes.count == before + 1)
    #expect(changes.last! == nil)
    let unbounded = LibraryPagesFilterState(histogram: .init(unknown: 2), onRangeChanged: { changes.append($0) })
    let count = changes.count; unbounded.setIncludeUnknown(true); #expect(changes.count == count && unbounded.showUnknown)
  }
  @Test func added_pages_bound_change_preserves_other_draft_and_unknown_change_preserves_both() throws {
    let state = LibraryPagesFilterState(range: .init(min: 20, max: 100))
    state.focus(true, upper: false)
    state.setText("35", upper: false)
    state.update(range: .init(min: 20, max: 200), histogram: .init())
    #expect(state.fromText == "35" && state.toText == "200" && state.fromFocused)
    state.setText("350", upper: true)
    state.update(range: .init(min: 50, max: 200), histogram: .init())
    #expect(state.fromText == "50" && state.toText == "350")
    state.setText("75", upper: false)
    state.update(range: .init(min: 50, max: 200, includeUnknown: true), histogram: .init(unknown: 4))
    #expect(state.fromText == "75" && state.toText == "350")
    // Dragging just the upper handle also leaves the lower field's uncommitted draft alone.
    let moved = libraryPageSliderPositions(range: .init(min: 50, max: 300))
    try state.drag(moved)
    #expect(state.fromText == "75" && state.toText == "300")
  }
  @Test func added_exact_pages_back_and_reopen_stay_inside_sheet_stack() {
    let state = LibraryFilterSheetState(panels: [.Pages], filters: .init(pages: .init(min: 35, max: 275)), shownCount: 3, initialPanel: .Pages)
    #expect(state.page == .Pages)
    state.back()
    #expect(state.page == nil)
    // A count refresh with the same custom range must not reopen it after Back.
    state.update(panels: [.Pages], filters: state.filters, facets: .init(), libraryTitlesById: [:], shownCount: 2, totalCount: 10)
    #expect(state.page == nil)
    state.push(.Pages)
    #expect(state.saved.pages == ["Pages"] && state.pagesState.fromText == "35" && state.pagesState.toText == "275")
    state.back(); state.open(at: .Pages)
    #expect(state.page == .Pages)
    state.open(at: nil)
    #expect(state.page == nil)
  }
  @Test func added_sort_and_view_controls_keep_open_five_stops_and_callback_values() {
    var sort: LibrarySortMode?; var sizes: [Int] = []; var fades: [Bool] = []; var shapes: [Bool] = []; var modes: [LibraryViewMode] = []
    let state = LibraryBrowseControlsState(sortMode: .LAST_READ, onSortModeChanged: { sort = $0 },
      onGridCellSizeDpChanged: { sizes.append($0) }, onFadeReadItemsChanged: { fades.append($0) }, onCoverAsPrintedChanged: { shapes.append($0) })
    state.onViewModeChanged = { modes.append($0) }; state.open()
    for i in 0...4 { state.setCoverSize(position: Double(i)); #expect(state.saved.expanded) }
    #expect(sizes == [70, 96, 140, 176, 240])
    state.setFadeReadItems(true); state.setCoverAsPrinted(true); state.setViewMode(.Grid)
    #expect(fades == [true] && shapes == [true] && modes == [.Grid] && state.saved.expanded)
    state.select(sectionID: "sort", optionID: LibrarySortMode.TITLE.rawValue)
    #expect(sort == .TITLE && state.saved.expanded)
    state.open(); state.setCoverSize(position: .nan); #expect(state.coverSize == .Huge)
  }
  @Test func added_issue_and_pages_sort_availability_keeps_selected_sort() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "sort", items: [screenItem()])
    var state = LibraryScreenState(input: input)
    #expect(!state.availableSortModes.contains(.ISSUE_COUNT) && !state.availableSortModes.contains(.PAGES))
    input.items = [screenItem(issues: 3)]; state = LibraryScreenState(input: input)
    #expect(state.availableSortModes.contains(.ISSUE_COUNT))
    input.items = []; input.sortMode = .ISSUE_COUNT; state = LibraryScreenState(input: input)
    #expect(state.availableSortModes.contains(.ISSUE_COUNT))
  }
  @Test func dockReopensTheSameChipAndSharesDraftWithSheet() {
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "dock", items: [])
    input.filterPanels = [.Author]
    input.filters = .init(authors: ["Lena Aster"])
    input.filterListMode = .init(title: "Reading", primaryLabel: "Save", countBefore: 2,
                                 onSaveNamed: { _ in }, onPrimary: {}, onCancel: {})
    let screen = LibraryScreenState(input: input)
    screen.tapAppliedFilter(at: 0)
    let dock = LibraryFilterSheetHost(screen: screen, docked: true).owner
    #expect(dock.page == .Author)
    dock.back()
    screen.tapAppliedFilter(at: 0)
    #expect(dock.page == .Author)
    dock.setFacetQuery("Len")
    dock.setFindQuery("Lena")
    dock.editedName = "Weekend"
    dock.editingRules = true
    let sheet = LibraryFilterSheetHost(screen: screen).owner
    #expect(sheet === dock && sheet.page == .Author && sheet.saved.facetQuery == "Len")
    sheet.listMode = input.filterListMode
    #expect(sheet.editedName == "Weekend" && sheet.editingRules && sheet.saved.findQuery == "Lena")
    screen.toggleFilters()
    #expect(!screen.saved.isFilterSheetOpen && !sheet.isPresented)
    screen.toggleFilters()
    #expect(screen.filterSession !== dock && screen.filterSession.editedName == nil)
  }
  @Test func added_saveable_sheet_sort_and_tags_roundtrip() throws {
    let sheet = LibraryFilterSheetState(panels: [.Genre, .Author], shownCount: 1)
    sheet.setFindQuery("Mystery"); sheet.push(.Author); sheet.setFacetQuery("Amari")
    let restored = try JSONDecoder().decode(LibraryFilterSheetSavedState.self, from: JSONEncoder().encode(sheet.saved))
    let owner = LibraryFilterSheetState(panels: [.Genre, .Author], shownCount: 1, saved: restored)
    #expect(owner.saved == sheet.saved && owner.page == .Author)
    let browse = LibraryBrowseControlsSavedState(expanded: true)
    #expect(try JSONDecoder().decode(LibraryBrowseControlsSavedState.self, from: JSONEncoder().encode(browse)) == browse)
    var tags = LibraryTagsSettingsSavedState(); tags.query = "Japan"; tags.unfoldedGroups["Asia"] = 31
    #expect(try JSONDecoder().decode(LibraryTagsSettingsSavedState.self, from: JSONEncoder().encode(tags)) == tags)
  }
}
