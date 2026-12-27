import CoreModel
import Foundation
import Synchronization
import Testing
@testable import FeatureLibrary

func slice55Book(_ id: String = "1", tags: [String] = ["Japan"], source: SourceType = .GRIMMORY) -> ReadableItem {
  ReadableItem(id: id, sourceType: source, libraryId: "library", title: "Book \(id)", format: .EPUB, bookMetadata: .init(tags: tags))
}
@MainActor struct LibraryScreens2SearchTagsAddedTests {
  @Test func added_search_debounce_policy_is_immediate_and_focus_belongs_to_task() {
    var queries: [String] = []
    let state = LibrarySearchPanelState(query: "", source: .GRIMMORY, sourceItems: [], results: [], onQueryChanged: { queries.append($0) })
    #expect(!state.focusRequested && state.sections == [.hint])
    state.requestFocus(); #expect(state.focusRequested)
    // Current Kotlin has no debounce or timer. Each edit is forwarded synchronously.
    state.setQuery("J"); state.setQuery("Ja"); state.setQuery("Japan")
    #expect(queries == ["J", "Ja", "Japan"] && state.scrollReset == 3)
    state.setQuery("Japan"); #expect(queries.count == 3)
    state.leave(.Cancel); state.requestFocus(); state.setQuery("ignored")
    #expect(!state.focusRequested && state.query == "Japan")
  }
  @Test func added_search_order_fifty_book_cap_show_all_last_and_series_has_no_tags() async throws {
    let books = (1...51).map { slice55Book(String($0)) }
    let state = LibrarySearchPanelState(query: "Japan", source: .GRIMMORY, sourceItems: books, results: books)
    try await state.resolveSuggestions()
    #expect(state.sections == [.tags, .books, .showAll])
    #expect(state.shown.count == 50 && state.shown.last?.id == "50")
    #expect(state.showAllLabel == "Show all 51 in All books")
    let series = LibrarySearchPanelState(query: "Japan", source: .GRIMMORY, sourceItems: books, results: books, isSeriesBrowseActive: true)
    try await series.resolveSuggestions(); #expect(series.suggestions.isEmpty && series.sections == [.books, .showAll])
    state.setQuery(" ")
    state.update(sourceItems: books, results: books, filters: .init(), panels: [], sorting: .init(), progress: [:], localIDs: [])
    try await state.resolveSuggestions(); #expect(state.sections == [.hint] && state.shown.isEmpty)
  }
  @Test func changingQueryImmediatelyRetiresTagsAndPreviousRowActions() async throws {
    let book = slice55Book()
    let state = LibrarySearchPanelState(query: "Japan", source: .GRIMMORY, sourceItems: [book], results: [book])
    try await state.resolveSuggestions()
    #expect(!state.suggestions.isEmpty)
    let old = state.query
    state.setQuery("Italy")
    #expect(state.shown == [book])
    state.submit()
    #expect(!state.isClosing)
    #expect(state.suggestions.isEmpty && !state.sections.contains(.tags))
    state.choose(.FilterByTag(.init(row: .ABOUT, value: "Japan")), forQuery: old)
    state.choose(.Open(book), forQuery: old)
    state.choose(.ShowAll, forQuery: old)
    #expect(!state.isClosing)
    state.update(sourceItems: [book], results: [book], filters: .init(), panels: [], sorting: .init(), progress: [:], localIDs: [])
    state.choose(.ShowAll, forQuery: state.query)
    #expect(state.isClosing)
  }
  @Test func added_search_none_and_suggestions_without_books() async throws {
    let state = LibrarySearchPanelState(query: " Japan ", source: .GRIMMORY, sourceItems: [slice55Book()], results: [])
    #expect(!state.sections.contains(.noMatches))
    try await state.resolveSuggestions()
    #expect(state.sections == [.tags])
    let none = LibrarySearchPanelState(query: "unknown", source: .GRIMMORY, sourceItems: [], results: [])
    try await none.resolveSuggestions(); #expect(none.sections == [.noMatches])
    none.submit(); #expect(!none.isClosing)
    none.setQuery("Salt")
    #expect(!none.sections.contains(.noMatches))
    none.clearNoMatches(forQuery: "unknown")
    #expect(none.query == "Salt")
    none.setQuery("")
    #expect(!none.sections.contains(.noMatches))
    let pending = LibrarySearchPanelState(query: "Salt", source: .LOCAL, sourceItems: [], results: [], resultsReady: false)
    #expect(!pending.sections.contains(.noMatches))
  }
  @Test func added_search_cancel_open_show_all_filter_use_host_outcomes_once() {
    let book = slice55Book()
    for outcome: LibrarySearchPanelOutcome in [.Cancel, .Open(book), .ShowAll, .FilterByTag(.init(row: .ABOUT, value: "Japan"))] {
      var queries: [String] = []; var changes: [LibraryFilterState] = []; var opened: [ReadableItem] = []; var closes = 0
      let state = LibrarySearchPanelState(query: "initial", source: .GRIMMORY, sourceItems: [book], results: [book], panels: [.Tag],
        onQueryChanged: { queries.append($0) }, onFiltersChanged: { changes.append($0) }, onOpenItem: { opened.append($0) }, onClosed: { _ in closes += 1 })
      state.setQuery("Japan"); state.leave(outcome)
      #expect(state.controller.isOpen && closes == 0)
      state.finishClosing(); state.finishClosing()
      #expect(closes == 1 && !state.controller.isOpen)
      switch outcome {
      case .ShowAll:
        #expect(state.query == "Japan" && state.filters.isEmpty && queries == ["Japan"] && opened.isEmpty)
        let heading = libraryGridHeading(kind: .Books, source: .LOCAL, filters: .init(), searchActive: !state.query.isEmpty, choosesView: true, viewCounts: [:], libraryTitlesById: [:], shownCount: 1, totalCount: 1)
        #expect(heading.title == "Results" && heading.count == "1")
      case .FilterByTag:
        #expect(state.query.isEmpty && state.filters == .init(tags: ["Japan"]))
        #expect(queries == ["Japan", ""] && changes == [.init(tags: ["Japan"])] && opened.isEmpty)
      case .Cancel:
        #expect(state.query == "initial" && state.filters.isEmpty && opened.isEmpty)
        #expect(queries == ["Japan", "initial"] && changes.isEmpty)
      case .Open:
        #expect(state.query == "initial" && state.filters.isEmpty && opened == [book])
        #expect(queries == ["Japan", "initial"] && changes.isEmpty)
      }
    }
  }
  @Test func hiddenFilterAppliesAndSubmitOpensFirst() {
    var queries: [String] = []; var filters = 0
    let state = LibrarySearchPanelState(query: "Japan", source: .LOCAL, sourceItems: [], results: [],
      onQueryChanged: { queries.append($0) }, onFiltersChanged: { _ in filters += 1 })
    state.leave(.FilterByTag(.init(row: .SET_IN, value: "Japan"))); state.finishClosing()
    #expect(queries == [""] && filters == 1 && state.filters.places == ["Japan"])
    var opened: ReadableItem?
    let book = slice55Book()
    let submit = LibrarySearchPanelState(query: "Book", source: .GRIMMORY, sourceItems: [book], results: [book], onOpenItem: { opened = $0 })
    submit.submit(); #expect(submit.isClosing && opened == nil)
    submit.finishClosing(); #expect(opened == book)
  }
  @Test func added_search_cancellation_does_not_publish_and_strip_slot_uses_screen_suggestions() async throws {
    let state = LibrarySearchPanelState(query: "Japan", source: .GRIMMORY, sourceItems: [slice55Book()], results: [])
    let cancelled = Task { try await state.resolveSuggestions() }; cancelled.cancel()
    do { try await cancelled.value; Issue.record("Cancelled suggestion task returned") } catch is CancellationError {} catch { throw error }
    #expect(state.suggestions.isEmpty)
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "search", items: [slice55Book()])
    input.searchPool = [slice55Book()]; input.searchQuery = "Japan"
    input.filterPanels = [.Tag]
    var picked: LibraryBrowseChip?
    var callbacks = LibraryScreenCallbacks(); callbacks.onFilterByTag = { picked = $0 }
    let screen = LibraryScreenState(input: input, callbacks: callbacks)
    try await screen.updateSuggestions(sorting: .init())
    #expect(screen.tagSuggestions.count == 1)
    let slots = LibraryScreenSlots()
    #expect(slots.headingActions != nil && slots.appliedFilters != nil && slots.filterSheet != nil && slots.searchTagStrip != nil && slots.dockedPanel == nil)
    let chip = try #require(screen.tagSuggestions.first?.chip)
    let version = screen.tagRevision
    try await screen.updateSuggestions(sorting: .init(tags: ["other": .init(kind: .ERA)]))
    screen.chooseSuggestion(chip, version: version)
    #expect(picked == nil)
    screen.chooseSuggestion(chip, version: screen.tagRevision)
    #expect(picked == chip)
    input.filterPanels = [.Genre]
    screen.update(input)
    try await screen.updateSuggestions(sorting: .init())
    #expect(screen.tagSuggestions.isEmpty)
  }
  @Test func added_tag_sort_guess_remains_about_until_saved_and_region_selection_is_live() async throws {
    var changes: [LibraryTagSortChange] = []; var source: SourceType?; var filtered: LibraryBrowseChip?; var closed = 0
    let state = LibraryTagSortSheetState(target: .init(source: .GRIMMORY, field: .TAG, name: "Japan"),
      onSort: { source = $0; changes += $1 }, onFilterByTag: { filtered = $0 }, onDismiss: { closed += 1 })
    #expect(state.guess?.kind == .PLACE && state.shown.kind == .THEME)
    #expect(state.explanation.contains("It is in About until you choose."))
    let books = (1...6).map { slice55Book(String($0)) } + [slice55Book("other", source: .KAVITA)]
    try await state.loadBooks(books)
    #expect(state.books.count == 6 && state.shownBooks.count == 5 && state.subtitle == "New tag · 6 books · Grimmory")
    state.selectKind(.PLACE)
    #expect(source == .GRIMMORY && changes.last?.choice == .init(kind: .PLACE, region: .ASIA) && state.isPresented)
    state.updateSorting(.init().with(changes)); #expect(state.shown.kind == .PLACE)
    state.selectRegion(.EUROPE); state.updateSorting(.init().with(changes))
    #expect(state.shown.region == .EUROPE)
    state.filterByIt(); #expect(filtered == .init(row: .SET_IN, value: "Japan") && closed == 1)
    state.dismiss(); #expect(closed == 1)
  }
  @Test func added_location_sort_has_no_kind_picker_and_unknown_region_is_elsewhere() {
    var changes: [LibraryTagSortChange] = []
    let state = LibraryTagSortSheetState(target: .init(source: .KAVITA, field: .LOCATION, name: "Gotham City"), onSort: { _, value in changes += value })
    #expect(state.shown == .init(kind: .PLACE, region: .ELSEWHERE) && state.guess == nil)
    state.selectKind(.ERA); #expect(changes.isEmpty)
    state.selectRegion(.AMERICAS); #expect(changes.last?.choice == .init(kind: .PLACE, region: .AMERICAS))
  }
  @Test func added_filters_long_press_opens_tag_sort_without_toggling_and_forwards_choices() async throws {
    let changes = Mutex<[(SourceType, [LibraryTagSortChange])]>([])
    let context = LibraryTagSortingContext(sortingBySource: [:], items: [slice55Book(tags: ["Drama", "Japan", "1990s"])],
      onSort: { source, value in changes.withLock { $0.append((source, value)) } },
      coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil)
    let state = LibraryFilterSheetState(panels: [.Tag, .SetIn, .When, .Genre], shownCount: 1, source: .GRIMMORY)
    await state.updateTagContext(context)
    for (panel, value): (LibraryFilterPanel, String) in [(.Tag, "Drama"), (.SetIn, "Japan"), (.When, "1990s")] {
      let action = try #require(state.tagSortAction(panel, value: value))
      action()
      let sheet = try #require(state.tagSheet)
      #expect(sheet.target == .init(source: .GRIMMORY, field: .TAG, name: value))
      #expect(state.filters.isEmpty && state.isPresented)
      sheet.selectKind(.THEME)
      #expect(changes.withLock { $0.last?.0 } == .GRIMMORY)
      #expect(changes.withLock { $0.last?.1 } == [.init(field: .TAG, name: value, choice: .init(kind: .THEME))])
      sheet.dismiss(); #expect(state.tagSheet == nil && state.isPresented)
    }
    #expect(state.tagSortAction(.Genre, value: "Drama") == nil)
    let noSource = LibraryFilterSheetState(panels: [.Tag], shownCount: 0)
    #expect(noSource.tagSortAction(.Tag, value: "Drama") == nil)
  }
  @Test func added_filters_long_press_location_uses_location_field_and_filter_by_it() async throws {
    let book = slice55Book(source: .KAVITA).copy { $0.comicMetadata = ComicMetadata(locations: ["Tokyo"]) }
    let state = LibraryFilterSheetState(panels: [.SetIn, .When, .Tag], shownCount: 1, source: .KAVITA)
    await state.updateTagContext(.init(sortingBySource: [:], items: [book], onSort: { _, _ in }, coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil))
    state.openTagSort(.SetIn, value: "Tokyo")
    let sheet = try #require(state.tagSheet)
    #expect(sheet.target.field == .LOCATION && sheet.shown.kind == .PLACE)
    try await sheet.loadBooks([book])
    sheet.filterByIt()
    #expect(state.filters.places == ["Tokyo"] && state.tagSheet == nil && state.isPresented)
  }
  @Test func added_tags_page_loading_source_order_threshold_accept_and_source_scope() async throws {
    let books = [slice55Book(tags: ["Japan", "Espionage"]), slice55Book("other", source: .KAVITA)]
    var changes: [LibraryTagSortChange] = []; var sources: [SourceType] = []
    let state = LibraryTagsSettingsState(source: .GRIMMORY, sourceOrder: [.LOCAL, .GRIMMORY], items: books,
      onSourceChanged: { sources.append($0) }, onSort: { _, value in changes += value })
    try await state.recompute(); #expect(state.model == nil)
    #expect(state.sources == [.LOCAL, .GRIMMORY, .KAVITA])
    state.updateSortings([:]); try await state.recompute()
    #expect(state.newEntries.count == 2 && !state.reviewsGuesses)
    state.accept(try #require(state.newEntries.first { $0.name == "Japan" }))
    #expect(changes.last?.choice == .init(kind: .PLACE, region: .ASIA))
    state.acceptAll(); #expect(changes.count == 3)
    state.setItems([slice55Book(tags: (1...11).map { "Tag \($0)" })]); try await state.recompute()
    #expect(state.newEntries.count == 11 && state.reviewsGuesses)
    state.selectSource(.LOCAL); try await state.recompute()
    #expect(sources == [.LOCAL] && state.newEntries.isEmpty)
  }
  @Test func added_tags_page_tabs_find_fold_and_sheet_updates() async throws {
    let sorting = LibraryTagSorting().with([.init(field: .TAG, name: "Japan", choice: .init(kind: .PLACE, region: .ASIA)), .init(field: .TAG, name: "Drama", choice: .init(kind: .THEME))])
    let state = LibraryTagsSettingsState(source: .GRIMMORY, items: [slice55Book(tags: ["Japan", "Drama"])], sortingBySource: [.GRIMMORY: sorting])
    try await state.recompute()
    #expect(state.shownSorted.map(\.name) == ["Japan"])
    state.setQuery(" jAP "); #expect(state.shownSorted.map(\.name) == ["Japan"])
    state.selectTab(.THEME); #expect(state.shownSorted.isEmpty)
    state.setQuery(""); #expect(state.shownSorted.map(\.name) == ["Drama"])
    let entries = state.sortedEntries
    #expect(state.shownChips(entries, group: "test", limit: 1).count == 1)
    state.unfold(group: "test", count: entries.count)
    #expect(state.shownChips(entries, group: "test", limit: 1).count == 2)
    #expect(state.shownChips(entries + entries, group: "test", limit: 1).count == 1)
    state.open(try #require(entries.first)); #expect(state.tagSheet != nil)
    state.updateSortings([:]); #expect(state.tagSheet?.choice == nil)
    state.tagSheet?.dismiss(); #expect(state.tagSheet == nil)
  }
  @Test func added_tag_facets_recompute_uses_classification_and_cancels() async throws {
    let state = LibraryFilterFacetsState(); let books = [slice55Book()]
    try await state.resolve(pool: books, filters: .init(), sorting: nil, statuses: [:], pages: [:], localIDs: [])
    #expect(state.value == nil)
    let sorting = LibraryTagSorting().with([.init(field: .TAG, name: "Japan", choice: .init(kind: .PLACE, region: .ASIA))])
    try await state.resolve(pool: books, filters: .init(), sorting: sorting, statuses: [:], pages: [:], localIDs: [])
    #expect(state.value?.places == ["Japan"] && state.value?.tags.isEmpty == true)
    let cancelled = Task { try await state.resolve(pool: books, filters: .init(), sorting: .init(), statuses: [:], pages: [:], localIDs: []) }; cancelled.cancel()
    do { try await cancelled.value; Issue.record("Cancelled facets task returned") } catch is CancellationError {} catch { throw error }
    #expect(state.value?.places == ["Japan"])
  }
}

private final class Slice55TagStore: LibraryTagChoiceStore {
  let calls = Mutex<[String]>([])
  var sortings: ModelFlow<ModelOrderedMap<SourceType, LibraryTagSorting>> {
    ModelFlow { AsyncThrowingStream { stream in stream.yield([:]); stream.finish() } }
  }
  func sort(source: SourceType, changes: [LibraryTagSortChange]) async throws {
    try Task.checkCancellation()
    calls.withLock { $0 += changes.map(\.name) }
  }
}
@MainActor struct LibraryScreens2StoreAddedTests {
  @Test func added_tags_owner_collects_store_and_serializes_user_choices_in_view_task() async throws {
    let store = Slice55TagStore()
    let state = LibraryTagsSettingsState(source: .GRIMMORY, items: [slice55Book(tags: ["Japan", "Drama"])], store: store)
    try await state.observeStore()
    #expect(state.newEntries.count == 2)
    let names = state.newEntries.map(\.name)
    for entry in state.newEntries { state.accept(entry) }
    let worker = Task { try await state.persistChoices() }
    for _ in 0..<200 where store.calls.withLock({ $0.count }) < 2 { await Task.yield() }
    worker.cancel()
    do { try await worker.value } catch is CancellationError {} catch { throw error }
    #expect(store.calls.withLock { $0 } == names)
  }
}
