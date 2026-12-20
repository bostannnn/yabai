import CoreModel
import FeatureReaderPreferences
import Foundation
import Synchronization
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryScreens3AddedTests {
  @Test func added_related_stack_back_close_all_and_removed_book() async throws {
    let first = slice56Book(); let other = slice56Book("2")
    var closed = 0
    let state = LibraryBookPageState(relatedPool: [first, other], onDismiss: { closed += 1 })
    state.open(first); try await state.resolveRelated()
    #expect(!state.canGoBack)
    state.showRelated(other); #expect(state.canGoBack && state.item == other)
    state.back(); #expect(!state.canGoBack && state.item == first)
    state.showRelated(other); state.close(); state.close()
    #expect(state.stack.isEmpty && closed == 1)
    state.open(first); state.showRelated(other)
    state.update(sourceItems: [first], actionContext: .init())
    #expect(!state.isPresented && closed == 2)
  }
  @Test func added_primary_labels_for_unstarted_chapter_page_finished_series() {
    let book = slice56Book()
    let state = LibraryBookPageState(); state.open(book)
    #expect(state.primaryLabel == "Start reading")
    for (progress, expected) in [
      (ItemProgressSummary(label: "", fraction: 0.4, chapter: 4, chapterCount: 6), "Continue · chapter 4 of 6"),
      (.init(label: "", fraction: 0.3, currentPage: 3, pageCount: 8), "Continue · page 3 of 8"),
      (.init(label: "", fraction: 1, isFinished: true), "Read again")
    ] {
      state.update(sourceItems: [book], actionContext: .init(progressByItemId: [book.id: progress]))
      #expect(state.primaryLabel == expected)
    }
    let series = ReadableItem(id: "kavita:series:42", sourceType: .KAVITA, libraryId: "lib", remoteId: "42", title: "Neon Ronin", format: .CBZ, issueCount: 3)
    state.open(series)
    #expect(state.primaryLabel == "Show issues")
  }
  @Test func added_action_tiles_conditions_partial_download_and_removals_at_end() {
    let book = slice56Book()
    let added = Mutex<[ReadableItem]>([])
    let state = LibraryBookPageState(actionContext: .init(downloadableItemIds: [book.id], deletableDownloadedItemIds: [book.id],
      onAddToList: { item in added.withLock { $0.append(item) } }))
    state.open(book)
    #expect(state.actions.map(\.label) == ["Mark finished", "Download", "Add to list"])
    #expect(state.removals == [.RemoveDownload])
    state.perform(.addToList); #expect(added.withLock { $0 } == [book])
    state.update(sourceItems: [book], actionContext: .init(progressByItemId: [book.id: .init(label: "", fraction: 0.4)],
      downloadableItemIds: [book.id], downloadingItemIds: [book.id]))
    #expect(state.showsMarkUnread)
    #expect(state.actions == [.markFinished, .downloading] && !state.actions[1].enabled)
    #expect(state.removals.isEmpty)
    state.update(sourceItems: [book], actionContext: .init(progressByItemId: [book.id: .init(label: "", fraction: 1)]))
    #expect(state.actions == [.markUnread] && !state.showsMarkUnread)
    let local = slice56Book(source: .LOCAL).copy { $0.isLocalImport = true }
    state.open(local)
    #expect(state.removals == [.RemoveImported] && state.actions == [.markFinished])
  }
  @Test func added_remove_imported_confirmation_and_download_callback() {
    let local = slice56Book(source: .LOCAL).copy { $0.isLocalImport = true }
    var removed: ReadableItem?
    let state = LibraryBookPageState(onDeleteImported: { removed = $0 })
    state.open(local); state.removeImported(); #expect(removed == nil && state.isPresented)
    state.remove(.RemoveImported); #expect(state.confirmRemove && state.isPresented)
    state.removeImported(); #expect(removed == local && !state.isPresented)
    let remote = slice56Book(); let deleted = Mutex<[ReadableItem]>([])
    let download = LibraryBookPageState(actionContext: .init(deletableDownloadedItemIds: [remote.id],
      onDeleteDownloadedItem: { item in deleted.withLock { $0.append(item) } }))
    download.open(remote); download.remove(.RemoveDownload)
    #expect(deleted.withLock { $0 } == [remote] && download.isPresented)
  }
  @Test func added_description_more_less_measurement_and_text_reset() {
    let state = LibraryExpandableTextState(text: "One line")
    state.measured(lineCount: 1); #expect(!state.showsToggle)
    state.measured(lineCount: 4); #expect(!state.showsToggle)
    state.measured(lineCount: 5); #expect(state.toggleLabel == "More" && state.showsToggle)
    state.toggle(); #expect(state.saved.expanded && state.toggleLabel == "Less")
    state.measured(lineCount: 2); #expect(state.overflows)
    state.toggle(); #expect(!state.saved.expanded)
    state.update("Different book"); #expect(!state.showsToggle)
  }
  @Test func added_tag_filter_long_press_location_genre_and_unfold() throws {
    let book = slice56Book().copy { $0.bookMetadata = .init(tags: ["Japan", "1960s", "Drama", "A", "B", "C", "D", "E"]) }
    var filtered: LibraryBrowseChip?
    let writes = Mutex<[LibraryTagSortChange]>([])
    let context = LibraryTagSortingContext(sortingBySource: [:], items: [book],
      onSort: { _, changes in writes.withLock { $0 += changes } }, coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil)
    let state = LibraryBookPageState(onFilterByTag: { filtered = $0 }); state.open(book)
    let row = try #require(state.tagRows(sorting: .init()).first)
    #expect(row.row == .ABOUT && state.shownTags(row).count == 6)
    state.unfold(row); #expect(state.shownTags(row).count == 8)
    state.sortTag(row: .ABOUT, value: "Japan", context: context)
    #expect(state.tagSheet?.target == .init(source: .GRIMMORY, field: .TAG, name: "Japan"))
    #expect(filtered == nil && state.isPresented)
    state.tagSheet?.selectKind(.PLACE); #expect(writes.withLock { $0.count } == 1)
    state.tagSheet?.dismiss(); state.sortTag(row: .GENRE, value: "Fantasy", context: context)
    #expect(state.tagSheet == nil)
    state.filterByTag(.init(row: .ABOUT, value: "Japan"))
    #expect(filtered == .init(row: .ABOUT, value: "Japan") && !state.isPresented)
    let comic = ReadableItem(id: "location", sourceType: .KAVITA, libraryId: "lib", title: "City", format: .CBZ, comicMetadata: .init(locations: ["Tokyo"]))
    state.open(comic); state.sortTag(row: .SET_IN, value: "Tokyo", context: context)
    #expect(state.tagSheet?.target.field == .LOCATION)
  }
  @Test func added_saved_stack_description_round_trip_and_context_menu_request() async throws {
    let first = slice56Book(); let second = slice56Book("2")
    let state = LibraryBookPageState(); state.open(first); state.showRelated(second)
    state.expandable.measured(lineCount: 5); state.expandable.toggle()
    state.unfoldedRows[.ABOUT] = ["A", "B", "C", "D", "E", "F", "G"]
    let saved = try JSONDecoder().decode(LibraryBookPageSavedState.self, from: JSONEncoder().encode(state.saved))
    let restored = LibraryBookPageState(); restored.restore(saved, items: [first, second])
    #expect(restored.stack == [first, second] && restored.expandable.saved.expanded)
    #expect(restored.unfoldedRows[.ABOUT] == state.unfoldedRows[.ABOUT])
    let task = Task { await restored.observeOpenRequests() }
    restored.openingContext(.init()).onOpenItemPage(first)
    for _ in 0..<100 where restored.item != first { await Task.yield() }
    #expect(restored.stack == [first])
    task.cancel(); await task.value
    restored.close()
    let remount = Task { await restored.observeOpenRequests() }
    for _ in 0..<20 { await Task.yield() }
    #expect(!restored.isPresented) // Remount must not replay a handled menu action.
    restored.openingContext(.init()).onOpenItemPage(second)
    for _ in 0..<100 where restored.item != second { await Task.yield() }
    #expect(restored.stack == [second])
    remount.cancel(); await remount.value
  }
  @Test func added_series_summary_card_scroll_name_and_search_context() throws {
    let issues = (1...3).map { n in ReadableItem(id: "kavita:item:\(n)", sourceType: .KAVITA, libraryId: "lib", title: "Issue \(n)", format: .CBZ, comicMetadata: .init(series: "Neon Ronin", issueNumber: String(n))) }
    let series = ReadableItem(id: "kavita:series:42", sourceType: .KAVITA, libraryId: "lib", title: "Neon Ronin", format: .CBZ,
      description: "A city at night.", issueCount: 3)
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "series", items: issues)
    input.actionContext = .init(progressByItemId: [issues[0].id: .init(label: "", fraction: 1), issues[1].id: .init(label: "", fraction: 0.5)])
    let screen = LibraryScreenState(input: input)
    let state = LibrarySeriesPageState(series: series, issues: issues, screen: screen)
    #expect(state.header.title == "Neon Ronin" && state.header.summary == "3 issues · 1 read · 1 in progress")
    #expect(state.next?.item == issues[1] && state.next?.inProgress == true)
    #expect(state.description.text == "A city at night." && screen.input.hasTopContent)
    #expect(!screen.input.showSortControl && screen.input.catalogKind == nil)
    #expect(state.navigationTitle == nil)
    // Same viewport report as LibraryScreen, even while the summary is still visible.
    screen.reportViewport(position: .init(index: 0, offset: 60), visible: [0, 1], scrolling: true, headerTitleVisible: false)
    #expect(state.navigationTitle == "Neon Ronin")
    screen.reportViewport(position: .init(), visible: [0], scrolling: false, headerTitleVisible: true)
    #expect(state.navigationTitle == nil)
    #expect(state.searchContext.placeholder == "Search Neon Ronin" && state.searchContext.tagPool.isEmpty)
    let search = state.makeSearchPanel(onQueryChanged: { _ in })
    #expect(search.model.placeholder == "Search Neon Ronin" && search.model.tagPool.isEmpty)
    input.items = [issues[2]]
    state.update(series: series, issues: issues, input: input)
    #expect(state.header.summary == "1 issue" && state.next?.item == issues[2])
    #expect(state.issues.count == 3) // Filtering does not narrow the series search pool.
    #expect(!screen.input.hasTopContent) // An unstarted issue opens directly on the grid.
    input.items = [issues[1]]
    input.searchQuery = "2"
    state.update(series: series, issues: issues, input: input)
    #expect(!screen.input.hasTopContent && screen.input.header == nil)
    #expect(state.searchContext.results == [issues[1]])
    input.searchQuery = ""
    state.update(series: series, issues: issues, input: input)
    #expect(screen.input.hasTopContent && screen.input.header != nil)
    input.initialScrollPosition = .init(index: 8, offset: 0)
    let restored = LibraryScreenState(input: input)
    #expect(!restored.headerTitleVisible)
  }
  @Test func added_series_see_all_and_list_callbacks_close_entire_sheet() {
    let book = slice56Book(); var series: ReadableItem?; let lists = Mutex<[String]>([])
    let state = LibraryBookPageState(actionContext: .init(onOpenList: { id in lists.withLock { $0.append(id) } }),
      onSeeAllInSeries: { series = $0 })
    state.open(book); state.showRelated(book); state.seeAllInSeries()
    #expect(series == book && !state.isPresented)
    state.open(book); state.openList("list-1")
    #expect(lists.withLock { $0 } == ["list-1"] && !state.isPresented)
  }
}
