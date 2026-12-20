import AppCore
import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import Testing

struct AppUiStateAddedTest {
  private let comic = ReadableItem(
    id: "issue", sourceType: .KAVITA, libraryId: "a", remoteFileType: "42", title: "Issue 1",
    format: .CBZ, comicMetadata: ComicMetadata(series: "  Star Courier  "))
  private let book = ReadableItem(
    id: "book", sourceType: .GRIMMORY, libraryId: "a", title: "Book", format: .EPUB)

  @Test func addedIPhoneLibraryStartsAtSmall() {
    #expect(AppUiState().libraryGridCellSizeDp == 176)
  }

  @Test func addedDefaultsAndSourceSpecificSelections() {
    // AppUiState.kt constructor and selectedLibrary* getters use only the selected source's overrides.
    let filters = LibraryFilterState(formats: [.PDF])
    var state = AppUiState(
      libraryFiltersBySource: [.GRIMMORY: filters],
      librarySearchQueriesBySource: [.GRIMMORY: " query "],
      librarySortsBySource: [.GRIMMORY: .TITLE],
      libraryFilterPanelsBySource: [.GRIMMORY: [.Pages, .Format, .Pages]],
      hydratedSources: [.GRIMMORY], sourceConnectivityBySource: [.GRIMMORY: .Offline])
    #expect(state.topLevel == .Library)
    #expect(state.sourceOrder == SourceType.allCases)
    #expect(state.selectedSource == .KAVITA)
    #expect(state.lastConnectedSources == nil)
    #expect(state.selectedReaderOpenMode == .Default)
    #expect(state.themeMode == .system)
    #expect(state.libraryGridCellSizeDp == defaultLibraryGridCellSizeDp)
    #expect(state.selectedLibraryFilters == LibraryFilterState())
    #expect(state.selectedLibrarySearchQuery == "")
    #expect(state.selectedLibrarySortMode == .LAST_READ)
    #expect(state.selectedLibraryFilterPanels == defaultVisibleLibraryFilterPanels(.KAVITA))
    #expect(!state.isSelectedSourceHydrated)
    #expect(state.selectedSourceConnectivity == .Unknown)
    state.selectedSource = .GRIMMORY
    #expect(state.selectedLibraryFilters == filters)
    #expect(state.selectedLibrarySearchQuery == " query ")
    #expect(state.selectedLibrarySortMode == .TITLE)
    #expect(state.selectedLibraryFilterPanels == [.Pages, .Format])
    #expect(state.isSelectedSourceHydrated)
    #expect(state.selectedSourceConnectivity == .Offline)
  }

  @Test func addedAvailabilityNeedsEverySelectedLibraryOfTheSelectedRemoteSource() {
    // AppUiState.kt selectedLibraryRemoteItemLocalStateSourceLibraryScopeIds filters source and library.
    let second = comic.copy { $0.id = "second"; $0.libraryId = "b" }
    var state = AppUiState(
      items: [comic, second, book], remoteItemLocalStateKnownSourceLibraryScopeIds: ["GRIMMORY:a", "KAVITA:b"])
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    state.libraryFiltersBySource[.KAVITA] = LibraryFilterState(fileLocations: [.SERVER])
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    state.libraryFiltersBySource[.KAVITA] = LibraryFilterState(fileLocations: [.LOCAL, .SERVER])
    #expect(state.isSelectedLibraryLocalAvailabilityPending)
    state.libraryFiltersBySource[.KAVITA] = LibraryFilterState(libraries: ["b"], fileLocations: [.LOCAL])
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    state.libraryFiltersBySource[.KAVITA] = LibraryFilterState(libraries: ["a", "b"], fileLocations: [.LOCAL])
    #expect(state.isSelectedLibraryLocalAvailabilityPending)
    state.remoteItemLocalStateKnownSourceLibraryScopeIds = ["KAVITA:a", "KAVITA:b"]
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
  }

  @Test func addedEmptyScopeRequiresGlobalKnowledgeAndLocalNeverWaits() {
    // AppUiState.kt isSelectedLibraryRemoteItemLocalStateKnown rejects empty requiredScopeIds
    // unless globally known. The outer getter excludes LOCAL regardless of filters.
    let filter = LibraryFilterState(libraries: ["absent"], fileLocations: [.LOCAL])
    var state = AppUiState(
      items: [comic], libraryFiltersBySource: [.KAVITA: filter, .LOCAL: filter],
      remoteItemLocalStateKnownSourceLibraryScopeIds: ["KAVITA:a", "KAVITA:absent"])
    #expect(state.isSelectedLibraryLocalAvailabilityPending)
    state.isRemoteItemLocalStateKnown = true
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
    state.isRemoteItemLocalStateKnown = false
    state.selectedSource = .LOCAL
    #expect(!state.isSelectedLibraryLocalAvailabilityPending)
  }

  @Test func addedSelectedItemUsesFirstCatalogMatchThenMatchingReaderOnly() {
    // AppUiState.kt selectedItem uses firstOrNull before takeIf, with Kotlin literal ID equality.
    let reader = book.copy { $0.title = "Open copy" }
    var state = AppUiState(items: [comic, book, reader], selectedReaderItem: reader)
    #expect(state.selectedItem == nil)
    state.selectedItemId = book.id
    #expect(state.selectedItem == book)
    state.items = [comic]
    #expect(state.selectedItem == reader)
    state.selectedItemId = "missing"
    #expect(state.selectedItem == nil)
    state.selectedItemId = "é"
    state.items = [book.copy { $0.id = "e\u{301}" }]
    state.selectedReaderItem = state.items.first
    #expect(state.selectedItem == nil)
  }

  @Test func addedSeriesNeedsGroupingAndKeyButDoesNotRequireMatchingItems() {
    // AppUiState.kt isSeriesBrowseActive checks profile and key presence, even for an empty key.
    var state = AppUiState(items: [comic])
    #expect(!state.isSeriesBrowseActive)
    state.selectedSeriesKeys = [.KAVITA: "", .GRIMMORY: "a::42"]
    #expect(state.isSeriesBrowseActive)
    #expect(state.selectedSeriesTitle == nil)
    state.selectedSource = .GRIMMORY
    #expect(!state.isSeriesBrowseActive)
    #expect(state.selectedSeriesTitle == nil)
  }

  @Test func addedSeriesUsesFirstMatchAndFallsBackToTitleForBlankOrMissingSeries() {
    // AppUiState.kt selectedSeriesTitle(sourceType) preserves a nonblank name verbatim.
    var state = AppUiState(
      items: [book, comic, comic.copy { $0.comicMetadata?.series = "Later" }],
      selectedSeriesKeys: [.KAVITA: "a::42"])
    #expect(state.selectedSeriesTitle == "  Star Courier  ")
    #expect(state.selectedLibraryContextTitle == "  Star Courier  ")
    state.selectedSource = .GRIMMORY
    #expect(state.selectedLibraryContextTitle == nil)
    #expect(state.selectedSeriesTitle(sourceType: .KAVITA) == "  Star Courier  ")
    state.items = [comic.copy { $0.comicMetadata?.series = " \t\u{00a0}" }]
    #expect(state.selectedSeriesTitle(sourceType: .KAVITA) == "Issue 1")
    state.items = [comic.copy { $0.comicMetadata = nil }]
    #expect(state.selectedSeriesTitle(sourceType: .KAVITA) == "Issue 1")
    state.selectedSeriesKeys[.KAVITA] = "a::other"
    #expect(state.selectedSeriesTitle(sourceType: .KAVITA) == nil)
  }

  @Test func addedShelfReservationAndVisibility() {
    // AppUiState.kt reserves for blank search outside series, then shows loading or content.
    var state = AppUiState()
    #expect(state.shouldReserveLibraryShelvesSlot)
    #expect(!state.shouldShowLibraryShelves)
    state.libraryShelvesState = .placeholderLoading()
    state.librarySearchQueriesBySource[.KAVITA] = "\u{00a0}\t"
    #expect(state.shouldShowLibraryShelves)
    state.libraryShelvesState = LibraryShelvesState(
      continueReading: [.init(item: comic, progress: .init(label: "Half", fraction: 0.5))])
    #expect(state.shouldShowLibraryShelves)
    state.librarySearchQueriesBySource[.KAVITA] = "find"
    #expect(!state.shouldReserveLibraryShelvesSlot)
    #expect(!state.shouldShowLibraryShelves)
    state.librarySearchQueriesBySource[.KAVITA] = nil
    state.selectedSeriesKeys[.KAVITA] = "a::42"
    #expect(!state.shouldReserveLibraryShelvesSlot)
    #expect(!state.shouldShowLibraryShelves)
  }

  @Test func addedStatePreservesLiteralTextInSourceMapsAndLists() {
    // AppUiState.kt data class equality compares UTF-16 values including map values and list entries.
    let first = "é"
    let second = "e\u{301}"
    #expect(AppUiState(selectedItemId: first) != AppUiState(selectedItemId: second))
    #expect(AppUiState(selectedSeriesKeys: [.KAVITA: first]) != AppUiState(selectedSeriesKeys: [.KAVITA: second]))
    let a = AppUiState(coldStartOrderedItemIdsBySource: [.LOCAL: [first]])
    let b = AppUiState(coldStartOrderedItemIdsBySource: [.LOCAL: [second]])
    #expect(a != b)
    #expect(AppReaderListContext(listId: "l", title: "t", itemIds: [first])
      != AppReaderListContext(listId: "l", title: "t", itemIds: [second]))
  }
}
