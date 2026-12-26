import CoreCommon
import CoreDatabase
import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryParityAddedTest {
  @Test("Added: 393-point grid at 3x has the expected columns for every cover size")
  func phonePixelGrid() throws {
    // Whole available width: 1179 px; gap 48 px. Adaptive divides the remaining
    // pixels evenly, returning the smallest cell when there is a remainder.
    let counts = [4, 3, 2, 2, 1]
    let widths: [Float] = [258, 361, 565, 565, 1179]
    for (index, size) in LibraryCoverSize.allCases.enumerated() {
      let value = try libraryGridColumns(
        availableWidth: 393, metrics: LibraryGridMetrics(cellSizeDp: size.cellSizeDp),
        pixelsPerPoint: 3)
      #expect(value.count == counts[index])
      let expected = widths[index]
      #expect(value.cellWidth == expected / 3)
    }
    let fractional = try libraryGridColumns(
      availableWidth: 100.5, metrics: LibraryGridMetrics(cellSizeDp: 240), pixelsPerPoint: 3)
    #expect(fractional.cellWidth == Float(302) / 3)
    #expect(throws: (any Error).self) {
      try libraryGridColumns(availableWidth: .nan, metrics: LibraryGridMetrics(), pixelsPerPoint: 3)
    }
  }
  @Test("Added: alphabet sections retain mixed-case ties and place hash first")
  func mixedCaseAlphabet() {
    #expect(
      alphabetNavigationSections(sectionKeys: ["b", "#", "A", "a", "B", "#", "A"]) == [
        "#", "A", "a", "b", "B",
      ])
    let starts = alphabetSectionStarts(sectionKeys: [nil, "a", "A", "a"])
    #expect(starts.keys == ["a", "A"])
    #expect(starts["a"] == 1)
    #expect(starts["A"] == 2)
    #expect(
      shouldShowLibraryBackToTop(
        firstVisibleItemIndex: 0, firstVisibleItemScrollOffset: 240, leadingContentItemCount: 2,
        columnCount: 4))
    #expect(
      !shouldShowLibraryBackToTop(
        firstVisibleItemIndex: 0, firstVisibleItemScrollOffset: 239, leadingContentItemCount: 2,
        columnCount: 4))
  }
  @Test("Added: searchable values differing only in case keep the first spelling and stable ties")
  func caseOnlyFacets() {
    let values = ["beta", "Alpha", "alpha", "ALPHA", "Beta"]
    #expect(
      searchableFacetDisplayValues(
        values: values, selectedValues: ["BETA", "Gamma"], valueKey: rootLower) == [
          "Alpha", "beta", "Gamma",
        ])
    #expect(
      searchableFacetDisplayValues(values: values, selectedValues: [], valueKey: { $0 }) == [
        "Alpha", "alpha", "ALPHA", "beta", "Beta",
      ])
    var calls = 0
    _ = searchableFacetDisplayValues(
      values: values, selectedValues: [], valueKey: rootLower,
      letterKey: {
        calls += 1
        return $0
      })
    #expect(calls == 2)
  }
  @Test("Added: heading counts use the requested grouping locale")
  func groupingLocale() {
    #expect(
      libraryGridHeading(
        kind: .Books, source: .LOCAL, filters: .init(tags: ["A"]), searchActive: false, choosesView: false, viewCounts: [:], libraryTitlesById: [:], shownCount: 1234, totalCount: 56789,
        locale: Locale(identifier: "de_DE"))
        == LibraryGridHeading(title: "All books", count: "1.234 of 56.789"))
    #expect(
      libraryGridHeading(
        kind: .Mixed, source: .LOCAL, filters: .init(tags: ["A"]), searchActive: true, choosesView: true, viewCounts: [:], libraryTitlesById: [:], shownCount: 1234, totalCount: 56789,
        locale: Locale(identifier: "de_DE")
      ).count == "1.234")
  }
  @Test("Added: coordinator keeps insertion order and preserves unrelated state")
  func orderedCoordinator() async throws {
    let store = FakeLibraryBrowsePreferencesStore()
    let coordinator = LibraryBrowseStateCoordinator(preferencesStore: store)
    var state = LibraryBrowseState(
      filtersBySource: [
        .GRIMMORY: LibraryFilterState(tags: ["x"]), .LOCAL: LibraryFilterState(tags: ["y"]),
      ], searchQueriesBySource: [.LOCAL: "old"])
    state = coordinator.updateFilters(
      currentState: state, selectedSource: .GRIMMORY, filters: LibraryFilterState(tags: ["z"]))
    #expect(state.filtersBySource.keys == [.GRIMMORY, .LOCAL])
    state = coordinator.updateSearchQuery(currentState: state, selectedSource: .KAVITA, query: "")
    #expect(state.searchQueriesBySource.keys == [.LOCAL, .KAVITA])
    #expect(state.searchQueriesBySource[.KAVITA] == "")
    state = coordinator.updateFadeReadItems(currentState: state, fadeReadItems: true)
    state = coordinator.updateCoverAsPrinted(currentState: state, coverAsPrinted: true)
    #expect(state.fadeReadItems && state.coverAsPrinted)
    let existential: any LibraryBrowsePreferencesStore = store
    try await existential.setCoverAsPrinted(true)
    #expect(!store.preferencesFlow.value.coverAsPrinted)  // Kotlin's optional default is a no-op.
  }
  @Test(
    "Added: cover setter dispatches through the protocol and all setters commit without collection")
  func silentSetters() async throws {
    try await withLibraryStore { fixture in
      let data = LibraryControlledDataStore()
      let store: any LibraryBrowsePreferencesStore = UserDefaultsLibraryBrowsePreferencesStore(
        dataStore: data, startupPreferences: fixture.startup, scope: fixture.scope)
      let filters = LibraryFilterState(tags: ["A"])
      try await store.setFilters(sourceType: .LOCAL, filters: filters)
      try await store.setSortMode(sourceType: .LOCAL, sortMode: .TITLE)
      try await store.setFilterPanels(sourceType: .LOCAL, panels: [.Format, .Tag])
      try await store.setGridCellSizeDp(gridCellSizeDp: 176)
      try await store.setFadeReadItems(fadeReadItems: true)
      try await store.setCoverAsPrinted(true)
      let saved = loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup)
      #expect(saved.filtersBySource[.LOCAL] == filters)
      #expect(saved.sortsBySource[.LOCAL] == .TITLE)
      #expect(saved.filterPanelsBySource[.LOCAL] == [.Format])
      #expect(saved.gridCellSizeDp == 176)
      #expect(saved.fadeReadItems && saved.coverAsPrinted)
      #expect(store.preferencesFlow.value == LibraryBrowsePreferences())
    }
  }
  @Test(
    "Added: IO fallback emits the latest startup cache before retry and cancellation stops retry")
  func fallbackAndCancellation() async throws {
    try await withLibraryStore { fixture in
      let data = LibraryControlledDataStore()
      let store = UserDefaultsLibraryBrowsePreferencesStore(
        dataStore: data, startupPreferences: fixture.startup, scope: fixture.scope,
        ioRetryDelayMillis: 30_000)
      _ = try await libraryFirst(data.collections) { $0 == 1 }
      let saved = LibraryBrowsePreferences(gridCellSizeDp: 176, coverAsPrinted: true)
      writeStartupLibraryBrowsePreferences(startupPreferences: fixture.startup, preferences: saved)
      data.fail()
      #expect(try await libraryFirst(store.preferencesFlow) { $0 == saved } == saved)
      #expect(data.collections.value == 1)
      fixture.scope.cancel()
    }
  }
  @Test("Added: a non-IO failure ends observation without replacing the startup state")
  func nonIOFailure() async throws {
    try await withLibraryStore { fixture in
      let data = LibraryControlledDataStore()
      let store = UserDefaultsLibraryBrowsePreferencesStore(
        dataStore: data, startupPreferences: fixture.startup, scope: fixture.scope,
        ioRetryDelayMillis: 0)
      _ = try await libraryFirst(data.collections) { $0 == 1 }
      data.fail(LibraryTestFailure.ended)
      // Joining the caller-owned scope proves the collector exited without another collection.
      try await fixture.waitForIdle()
      #expect(data.collections.value == 1)
      #expect(store.preferencesFlow.value == LibraryBrowsePreferences())
    }
  }
  @Test(
    "Added: the database tag store observes writes, honors the clock and accepts an empty batch")
  func databaseTagChoices() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = LibraryTagChoiceDao(database: database)
    let calls = CurrentValueFlow(0)
    let store = DatabaseLibraryTagChoiceStore(
      dao: dao,
      clock: {
        calls.update { $0 += 1 }
        return 123
      })
    let scope = TaskScope()
    defer { scope.cancel() }
    let observed = CurrentValueFlow<ModelOrderedMap<SourceType, LibraryTagSorting>?>(nil)
    let collector = scope.launch { for try await value in store.sortings { observed.set(value) } }
    _ = try await libraryFirst(observed) { $0 != nil }
    try await store.sort(source: .KAVITA, changes: [])
    #expect(calls.value == 0)
    try await store.sort(
      source: .KAVITA,
      changes: [
        LibraryTagSortChange(
          field: .TAG, name: "Japan", choice: LibraryTagChoice(kind: .PLACE, region: .ASIA))
      ])
    _ = try await libraryFirst(observed) { $0?[.KAVITA]?.regionOfTag("Japan") == .ASIA }
    var iterator = dao.observeChoices().makeAsyncIterator()
    let rows = try #require(await iterator.next())
    #expect(rows.first?.chosenAtEpochMillis == 123)
    #expect(calls.value == 1)
    scope.cancel()
    _ = await collector.result
  }
  @Test("Added: tag source grouping is first-seen and duplicate choices replace in place")
  func tagMapOrder() {
    let rows = [
      LibraryTagChoiceEntity(
        sourceType: "LOCAL", field: "TAG", tagKey: "z", kind: "THEME", region: nil,
        chosenAtEpochMillis: 1),
      LibraryTagChoiceEntity(
        sourceType: "KAVITA", field: "LOCATION", tagKey: "city", kind: "GONE", region: "GONE",
        chosenAtEpochMillis: 1),
      LibraryTagChoiceEntity(
        sourceType: "LOCAL", field: "TAG", tagKey: "a", kind: "PLACE", region: "GONE",
        chosenAtEpochMillis: 1),
      LibraryTagChoiceEntity(
        sourceType: "LOCAL", field: "TAG", tagKey: "z", kind: "ERA", region: nil,
        chosenAtEpochMillis: 2),
    ]
    let result = rows.toLibraryTagSortings()
    #expect(result.keys == [.LOCAL, .KAVITA])
    #expect(result[.LOCAL]?.tags.keys == ["z", "a"])
    #expect(result[.LOCAL]?.tags["z"]?.kind == .ERA)
    #expect(result[.LOCAL]?.tags["a"]?.region == nil)
    #expect(result[.KAVITA]?.locationRegions["city"] == .ELSEWHERE)
    #expect(LibraryTagSortingContext.Empty.sortingFor(source: .LOCAL) == LibraryTagSorting())
    let loading = LibraryTagSortingContext(
      sortingBySource: nil, items: [], onSort: { _, _ in }, coverImageUrlProvider: { _, _ in nil },
      onOpenTagSettings: nil)
    #expect(loading.sortingFor(source: .LOCAL) == nil)
  }
  @Test("Added: canonical issue order handles fractions, long numbers and stable ties")
  func naturalNumbers() {
    func item(_ id: String, _ number: String) -> ReadableItem {
      ReadableItem(
        id: id, sourceType: .KAVITA, libraryId: "l", title: "Issue", format: .CBZ,
        comicMetadata: ComicMetadata(issueNumber: number))
    }
    let items = [
      item("huge", "9999999999999999999999999999999999999999999999"), item("b", "2.10"),
      item("a", "2.1"), item("small", "2.01"),
    ]
    #expect(items.sortedInCanonicalSeriesIssueOrder().map(\.id) == ["small", "b", "a", "huge"])
    #expect(
      buildVisibleLibraryItems(
        sourceItems: items, filterState: LibraryFilterState(), searchQuery: "", sortMode: .TITLE,
        forceSeriesIssueOrder: true, preserveInputOrder: true) == items)
  }
  @Test("Added: progress boundaries and invalid numeric inputs match Kotlin")
  func progressEdges() throws {
    let just = ItemProgressSummary(label: "", fraction: 0.125, currentPage: 1, pageCount: 8)
    #expect(just.isJustStarted && just.hasStarted && !just.isComplete)
    #expect(try just.tileLabel == nil)
    #expect(try just.tileBarFraction == nil)
    #expect(try just.pageProgressLabel == "1/8")
    #expect(try just.detailLabel == "13% · 1/8")
    #expect(
      try ItemProgressSummary(label: "", fraction: 0.5, pageCount: 10).detailLabel == "50% · 5/10")
    #expect(try ItemProgressSummary(label: "", fraction: .infinity).percentLabel == "100%")
    #expect(throws: (any Error).self) {
      try ItemProgressSummary(label: "", fraction: .nan).percentLabel
    }
    #expect(Optional<ItemProgressSummary>.none.readingStatus() == .NOT_STARTED)
    #expect(Optional(just).readingStatus() == .NOT_STARTED)
    #expect(
      Optional(ItemProgressSummary(label: "", fraction: 0, isFinished: true)).readingStatus() == .FINISHED)
    #expect(libraryPageBoundInput(text: "١٢٣٤٥٦") == "١٢٣٤٥")
    #expect(parseLibraryPageBound(text: "١٢٣") == 123)
  }
}
