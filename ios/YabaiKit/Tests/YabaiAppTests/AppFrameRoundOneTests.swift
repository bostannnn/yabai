import CoreDatabase
import CoreModel
import FeatureJournal
import SwiftUI
import Testing
import YabaiUI

@testable import AppCore
@testable import FeatureLibrary
@testable import FeatureLibraryShelves
@testable import YabaiApp

@MainActor @Suite struct AppFrameRoundOneTests {
  private func book(_ id: String, source: SourceType = .KAVITA, format: FormatType = .EPUB)
    -> ReadableItem
  {
    .init(id: id, sourceType: source, libraryId: "lib", title: id, format: format)
  }

  private func install(_ books: [ReadableItem], in frame: PhoneFrame, source: SourceType)
    async throws
  {
    let graph = frame.graph
    graph.owner.openLibrarySource(source)
    try await graph.stores.remoteCatalog.replaceSourceCatalog(
      sourceType: source,
      libraries: [
        .init(
          id: "lib", sourceType: source.rawValue, title: "Test", remoteId: "1", contentType: "BOOKS"
        )
      ], items: books.map { $0.toEntity(updatedAtEpochMillis: 1) }, syncGroups: [])
    try await eventually {
      graph.owner.uiState.selectedSource == source && graph.owner.uiState.items.count == books.count
    }
  }

  @Test(arguments: [AppTab.journal, .settings])
  func sourceSearchAndCancel(origin: AppTab) async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let books = ["Remote Book", "Некрополи Петербурга"].map { book($0, source: .GRIMMORY) }
      try await install(books, in: frame, source: .GRIMMORY)
      try await eventually { owner.uiState.visibleItems.count == 2 }
      frame.select(origin)
      try await eventually { frame.tab == origin }
      frame.select(.search)
      let panel = try #require(frame.search)
      try await eventually {
        frame.updateSearch(owner.uiState)
        return panel.revision > 0 && !panel.sections.contains(.showAll)
      }
      #expect(panel.query.isEmpty && frame.tab == .search)
      panel.setQuery("петербурга")
      try await eventually {
        frame.updateSearch(owner.uiState)
        return panel.shown.map(\.title) == ["Некрополи Петербурга"]
      }
      panel.setQuery("xyz987")
      panel.submit()
      #expect(!panel.isClosing)
      try await eventually {
        frame.updateSearch(owner.uiState)
        return panel.shown.isEmpty && panel.model.tagPool.count == 2
      }
      frame.cancelSearch()
      #expect(frame.tab == origin)
      #expect(owner.uiState.selectedLibrarySearchQuery.isEmpty)
    }
  }

  @Test func recentIncludesFilteredBooksAndOpenLeavesTheGridAlone() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let item = book("Hidden", source: .GRIMMORY)
      try await install([item], in: frame, source: .GRIMMORY)
      let filters = LibraryFilterState(formats: [.PDF])
      owner.onLibraryFiltersChanged(filters)
      owner.onLibrarySearchQueryChanged("previous")
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("")
      var ui = owner.uiState
      ui.progressByItemId[item.id] = .init(label: "Resume", fraction: 0.3, lastReadAtEpochMillis: 100)
      frame.updateSearch(ui)
      try await eventually { panel.shown.map(\.id) == [item.id] }
      panel.leave(.Open(item))
      panel.finishClosing()
      #expect(owner.uiState.selectedLibrarySearchQuery == "previous")
      #expect(owner.uiState.selectedLibraryFilters == filters)
    }
  }

  @Test func localSearchDoesNotEditTheGridUntilShowAll() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let hidden = book("Mountain", source: .GRIMMORY)
      try await install([hidden], in: frame, source: .GRIMMORY)
      let filters = LibraryFilterState(formats: [.PDF])
      owner.onLibraryFiltersChanged(filters)
      owner.onLibrarySearchQueryChanged("previous")
      for cancel in [true, false] {
        frame.select(.search)
        let panel = try #require(frame.search)
        panel.setQuery("mount")
        try await eventually { panel.shown.map(\.id) == [hidden.id] }
        #expect(owner.uiState.selectedLibrarySearchQuery == "previous")
        #expect(owner.uiState.selectedLibraryFilters == filters)
        if cancel {
          frame.cancelSearch()
          #expect(owner.uiState.selectedLibrarySearchQuery == "previous")
          #expect(owner.uiState.selectedLibraryFilters == filters)
        } else {
          panel.leave(.ShowAll)
          panel.finishClosing()
        }
      }
      try await eventually { owner.uiState.visibleItems.map(\.id) == [hidden.id] }
      #expect(owner.uiState.selectedLibraryFilters.isEmpty)
      #expect(owner.uiState.selectedLibrarySearchQuery == "mount")
      owner.onLibrarySearchQueryChanged(" ")
      #expect(owner.uiState.selectedLibraryFilters == filters)
      owner.showAllSearchResults("  ")
      #expect(owner.uiState.selectedLibraryFilters == filters)
      owner.showAllSearchResults("mount")
      owner.onLibraryFiltersChanged(.init(formats: [.EPUB]))
      owner.onLibrarySearchQueryChanged("")
      #expect(owner.uiState.selectedLibraryFilters.formats == [.EPUB])
    }
  }

  @Test func openSeriesSearchIgnoresFiltersButKeepsItsKey() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let issue = book("Salt", format: .CBZ)
      try await install([issue, book("Salt elsewhere")], in: frame, source: .KAVITA)
      owner.onItemSelected(try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      owner.onLibraryFiltersChanged(.init(formats: [.EPUB]))
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("salt")
      try await eventually { panel.shown.map(\.id) == [issue.id] }
      #expect(panel.model.tagPool.isEmpty)
      #expect(panel.model.placeholder == "Title or number" && panel.showAllLabel == "Show all 1")
      panel.leave(.ShowAll)
      panel.finishClosing()
      try await eventually { owner.uiState.visibleItems.map(\.id) == [issue.id] }
      #expect(owner.uiState.isSeriesBrowseActive)
    }
  }

  @Test func settingsSearchIgnoresHiddenSeriesAndTracksCatalogChanges() async throws {
    try await withFrame { frame, _ in
      let issue = book("Salt", format: .CBZ)
      let other = book("Mountain")
      let root = LibraryFilterState(formats: [.CBZ])
      let owner = frame.graph.owner
      try await install([issue, other], in: frame, source: .KAVITA)
      owner.onLibraryFiltersChanged(root)
      owner.onLibrarySearchQueryChanged("previous")
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      owner.onLibrarySearchQueryChanged("salt")
      frame.select(.settings)
      try await eventually { frame.tab == .settings }
      frame.select(.search)
      let panel = try #require(frame.search)
      #expect(panel.model.placeholder == "Search Kavita")
      #expect(panel.query == "previous" && panel.filters == root)
      panel.setQuery("mountain")
      try await eventually {
        frame.updateSearch(owner.uiState)
        return panel.shown.map(\.id) == [other.id]
      }
      frame.cancelSearch()
      #expect(
        owner.uiState.isSeriesBrowseActive && owner.uiState.selectedLibrarySearchQuery == "salt")
      frame.select(.search)
      let live = try #require(frame.search)
      live.setQuery("mountain")
      let added = book("Mountain 2")
      try await frame.graph.stores.remoteCatalog.replaceSourceCatalog(
        sourceType: .KAVITA,
        libraries: [
          .init(id: "lib", sourceType: "KAVITA", title: "Test", remoteId: "1", contentType: "BOOKS")
        ], items: [issue, other, added].map { $0.toEntity(updatedAtEpochMillis: 2) }, syncGroups: []
      )
      try await eventually {
        frame.updateSearch(owner.uiState)
        return live.shown.count == 2
      }
      live.leave(.ShowAll)
      live.finishClosing()
      try await eventually {
        frame.tab == .library && !owner.uiState.isSeriesBrowseActive
          && owner.uiState.visibleItems.count == 2
      }
      #expect(owner.uiState.selectedLibrarySearchQuery == "mountain")
      owner.onLibrarySearchQueryChanged("")
      try await eventually { owner.uiState.selectedLibraryFilters == root }
    }
  }

  @Test func journalSearchAppliesTagsToTheRootAndOpensBooksOutsideTheSeries() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let issue = book("Salt", format: .CBZ)
      let other = book("Mountain")
      try await install([issue, other], in: frame, source: .KAVITA)
      let series = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue])
      let root = LibraryFilterState(formats: [.EPUB])
      owner.onLibraryFiltersChanged(root)
      owner.onLibrarySearchQueryChanged("previous")
      for tag in [true, false] {
        owner.onItemSelected(series)
        try await eventually { owner.uiState.isSeriesBrowseActive }
        owner.onLibraryFiltersChanged(.init(formats: [.CBZ]))
        frame.select(.journal)
        try await eventually { frame.tab == .journal }
        frame.select(.search)
        let panel = try #require(frame.search)
        let chip = LibraryBrowseChip(row: .GENRE, value: "Adventure")
        if tag {
          #expect(panel.filters == root && panel.query == "previous")
          panel.leave(.FilterByTag(chip))
        } else {
          panel.setQuery("mountain")
          try await eventually { panel.shown.contains(other) }
          panel.leave(.Open(other))
        }
        panel.finishClosing()
        try await eventually { owner.uiState.topLevel == .Library && !owner.uiState.isSeriesBrowseActive }
        #expect(owner.uiState.selectedLibrarySearchQuery.isEmpty)
        #expect(owner.uiState.selectedLibraryFilters == root.filteringBy(chip))
      }
    }
  }

  @Test func seeAllReplacesInProgressAndEndsTheSearch() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let item = book("First", source: .GRIMMORY).copy { $0.bookMetadata = .init(seriesName: "Sea") }
      try await install([item], in: frame, source: .GRIMMORY)
      owner.onLibraryFiltersChanged(.init(readingStatuses: [.IN_PROGRESS]))
      owner.showAllSearchResults("First")
      let route = frame.library
      route.update(owner.uiState)
      route.book.open(item)
      route.configure(route.book)
      route.book.seeAllInSeries()
      try await eventually { owner.uiState.selectedLibrarySearchQuery.isEmpty }
      #expect(owner.uiState.selectedLibraryFilters == LibraryFilterState(series: ["Sea"]))
    }
  }

  @Test func readerIssueDoesNotSpendRefreshInterval() async throws {
    try await withFrame { frame, _ in
      let graph = frame.graph
      let owner = graph.owner
      let publication = try #require(
        Mirror(reflecting: owner).descendant("state") as? AppStatePublication)
      publication.publish(AppUiState(selectedSource: .KAVITA).withConnection(
        .KAVITA, .init(source: .KAVITA, hasStoredSession: true)))
      let issue = RemoteReaderIssue(
        id: 1, item: book("Closed"), failure: .ServerUnreachable(.KAVITA),
        retained: nil, mode: .Default)
      graph.services.reader.opening.issue = issue
      let coordinator = AppLibraryAutoRefreshCoordinator(lastSyncedAt: { _ in nil }, nowEpochMillis: { 100 })
      var calls = 0
      @MainActor func show() {
        if owner.libraryRefreshSource(active: true) != nil {
          coordinator.refreshIfDue(state: owner.uiState) { calls += 1 }
        }
      }
      show()
      #expect(calls == 0)
      owner.dismissReaderIssue(issue)
      show()
      #expect(calls == 1)
      show()
      #expect(calls == 1)
    }
  }

  @Test func lateCompletionHasADismissalPath() async throws {
    try await withFrame { frame, _ in
      let graph = frame.graph
      let current = book("Salt", format: .CBZ)
      try await install([current], in: frame, source: .KAVITA)
      try await eventually {
        graph.owner.uiState.isSelectedSourceHydrated
          && graph.owner.uiState.connection(.KAVITA).isSessionKnown
      }
      let reader = graph.services.reader
      let publication = try #require(
        Mirror(reflecting: graph.owner).descendant("state") as? AppStatePublication)
      publication.change {
        $0 = $0.withConnection(.KAVITA, .init(source: .KAVITA, hasStoredSession: true))
        $0.selectedSource = .KAVITA
        $0.selectedItemId = current.id
        $0.selectedReaderItem = current
        $0.activeReader = .CBZ
      }
      let pending = reader.onReaderCompletionRequested(
        stateProvider: publication.provider, updateState: publication.update,
        scope: graph.ownerScope, refreshProgress: {})
      let job = try #require(pending)
      reader.onBackPressed(
        stateProvider: publication.provider, updateState: publication.update,
        scope: graph.ownerScope, catalogItemsProvider: { [current] }, refreshProgress: {},
        onSyncFailures: { _ in })
      #expect(graph.owner.uiState.refreshSource(active: true, downloads: false) == .KAVITA)
      try await job.value
      #expect(graph.owner.uiState.readerCompletionState == nil)
      #expect(graph.owner.uiState.refreshSource(active: true, downloads: false) == .KAVITA)
      // Back now discards the lookup. Exercise the original orphan-sheet recovery explicitly.
      publication.change { $0.readerCompletionState = .init(itemId: current.id, nextItemId: nil) }
      let ui = graph.owner.uiState
      #expect(ui.items.contains { $0.id == current.id })
      #expect(!ui.isReading)
      #expect(ui.readerCompletionState?.itemId == current.id)
      #expect(ui.refreshSource(active: true, downloads: false) == nil)
      frame.update(ui)
      let state = try #require(frame.finished.current(current.id))
      state.back()
      state.didDismiss()
      try await eventually {
        graph.owner.uiState.refreshSource(active: true, downloads: false) == .KAVITA
      }
    }
  }

  @Test(arguments: [false, true])
  func leavingReaderInvalidatesReadNextSynchronously(swipe: Bool) async throws {
    try await withFrame { frame, directory in
      let owner = frame.graph.owner
      let first = try await UnifiedReaderAppFlowTest().importBook(frame, directory)
      let url = directory.appendingPathComponent("Second.cbz")
      try FileManager.default.copyItem(at: directory.appendingPathComponent("Imported Akira.cbz"), to: url)
      let imported = try await owner.importDocument(url)
      let next = try #require(imported)
      owner.onListItemSelected(first, listContext: .init(
        listId: "list", title: "Reading", itemIds: [first.id, next.id]))
      owner.onReaderCompletionRequested()
      try await eventually { owner.uiState.readerCompletionState?.nextItemId == next.id }

      owner.startReaderCompletionNextItem()
      if swipe { frame.keep(0, in: .library) } else { frame.closeReader() }
      // Check before the queued lookup or the cache-trimming task gets a turn.
      #expect(owner.uiState.readerCompletionState == nil)
      #expect(owner.uiState.selectedItemId == first.id)
      try await eventually { !owner.uiState.isReading }
      #expect(owner.uiState.selectedItemId == nil)
    }
  }

  @Test func finishedRefreshesNextWithoutLosingDraft() async throws {
    try await withFrame { frame, _ in
      let current = book("A")
      let next = book("B")
      var ui = AppUiState(selectedItemId: current.id, activeReader: .EPUB, items: [current, next])
      ui.readerCompletionState = .init(itemId: current.id, nextItemId: next.id)
      frame.update(ui)
      let state = try #require(frame.finished.current(current.id))
      #expect(state.buttons.contains("Read next"))
      state.openNote()
      state.review.reviewText = " unfinished "
      ui.items = [current]
      frame.update(ui)
      #expect(state.buttons == ["Back to library"])
      ui.items = [current, next.copy { $0.title = "Renamed" }]
      frame.update(ui)
      #expect(state.next?.item.title == "Renamed")
      #expect(frame.finished.current(current.id) === state)
      #expect(state.noteOpen && state.review.reviewText == " unfinished ")
    }
  }

  @Test func filterWindowChangeRetainsFacetAndScroll() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let item = book("A")
      var ui = AppUiState(
        selectedSource: .KAVITA, items: [item],
        librarySortsBySource: [.KAVITA: .DATE_ADDED], visibleItems: [item],
        libraryBrowseContextKey: "home")
      ui.sourceItems = [item]
      ui.libraryShelvesState.pile = [
        .init(item: item, progress: .init(label: "Half", fraction: 0.5), lastReadAtEpochMillis: 10)
      ]
      route.update(ui)
      let home = try #require(route.home)
      let window = try #require(home.paging)
      home.openFilters(nil)
      let host = LibraryFilterSheetHost(screen: home)
      let sheet = host.owner
      #if os(macOS)
        var slots = LibraryScreenSlots()
        slots.filterSheet = { _ in AnyView(host) }
        let grid = NSHostingView(rootView: LibraryScreen(state: home, slots: slots))
        grid.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
        try await eventually {
          grid.layoutSubtreeIfNeeded()
          return window.revision > 0
        }
      #endif
      sheet.push(.Genre)
      sheet.setFacetQuery("Fan")
      sheet.toggle(.Genre, value: "Fantasy")
      ui.libraryFiltersBySource[.KAVITA] = sheet.filters
      ui.libraryBrowseContextKey = "fantasy"
      route.update(ui)
      let updated = try #require(route.home)
      #expect(updated === home)
      #expect(updated.paging != nil && updated.paging !== window)
      #expect(
        updated.saved.isFilterSheetOpen && sheet.page == .Genre && sheet.saved.facetQuery == "Fan")
      let dock = LibraryFilterSheetHost(screen: updated, docked: true)
      #expect(dock.owner === sheet)
      #expect(updated.pendingScrollRestore == nil && updated.scrollCommand?.position.index == 1)
      #if os(macOS)
        try await eventually {
          grid.layoutSubtreeIfNeeded()
          return (updated.paging?.revision ?? 0) > 0 && updated.scrollCommand?.position.index == 1
        }
        #expect(sheet.page == .Genre && sheet.saved.facetQuery == "Fan")
      #else
        try await updated.restoreIfReady()
        #expect(updated.scrollCommand?.position.index == 1)
      #endif
      ui.librarySearchQueriesBySource[.KAVITA] = "A"
      route.update(ui)
      #expect(route.home === home && home.paging == nil)
    }
  }

  @Test func selectFromPileBeyondLoadedPage() async throws {
    try await withFrame { frame, _ in
      let books = (0..<220).map { book("Book \($0)") }
      try await install(books, in: frame, source: .KAVITA)
      var ui = frame.graph.owner.uiState
      ui.librarySortsBySource[.KAVITA] = .DATE_ADDED
      ui.visibleItems = books
      ui.remoteDownloadActionAvailability = .init(
        downloadableItemIds: ModelStringSet(books.map(\.id)))
      let route = frame.library
      route.update(ui)
      let home = try #require(route.home)
      try await home.paging?.refresh()
      #expect(home.renderedItems.count == 180)
      let loaded = ModelStringSet(home.renderedItems.map(\.id))
      let offPage = try #require(books.first { !loaded.contains($0.id) })
      ui.sourceItems = books
      ui.libraryShelvesState.pile = [
        .init(item: offPage, progress: .init(label: "Half", fraction: 0.5), lastReadAtEpochMillis: 5)
      ]
      route.update(ui)
      let page = try #require(home.input.foldPage)
      #expect(page.front?.item == offPage)
      let action = try #require(
        home.pileActions(for: offPage, details: page.showDetails).first { $0.title == "Select" && $0.enabled })
      action.action()
      #expect(home.selectionMode && home.selectedIds == [offPage.id])
      home.closeSelection()
      ui.visibleItems.removeAll { $0.id == offPage.id }
      route.update(ui)
      #expect(!home.pileActions(for: offPage, details: page.showDetails).contains { $0.title == "Select" && $0.enabled })
    }
  }

  #if os(macOS)
    @Test func journalDoesNotWarmOrSubscribeDuringReading() async throws {
      try await withFrame { frame, directory in
        frame.start.finish()
        let imported = try await UnifiedReaderAppFlowTest().importBook(frame, directory)
        let owner = frame.graph.owner
        let host = NSHostingView(
          rootView: Color.clear.modifier(JournalSubscription(frame: frame, foreground: true)))
        host.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(1750))
        #expect(owner.uiState.isReading)
        #expect(!frame.journal.warm && frame.journal.snapshot == nil)
        var reading = owner.uiState
        reading.topLevel = .Journal
        #expect(!frame.journal.shouldCollect(reading, foreground: true))
        try await owner.onBackPressed()
        frame.select(.journal)
        try await eventually {
          host.layoutSubtreeIfNeeded()
          return frame.journal.snapshot != nil
        }
        owner.onItemSelected(imported)
        try await eventually {
          host.layoutSubtreeIfNeeded()
          return owner.uiState.isReading && frame.journal.snapshot == nil && !frame.journal.warm
        }
      }
    }
  #endif

  @Test func seriesHasTheLibraryConnectionControl() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let issue = book("Salt", format: .CBZ)
      var ui = AppUiState(
        selectedSource: .KAVITA, items: [issue], selectedSeriesKeys: [.KAVITA: "lib::Salt"],
        visibleItems: [issue], sourceConnectivityBySource: [.KAVITA: .Offline])
      route.update(ui)
      let series = try #require(route.series)
      #expect(series.screen.input.foldPage === series.page)
      #expect(route.connectionBadge?.retry != nil)
      ui.sourceConnectivityBySource[.KAVITA] = .Checking
      route.update(ui)
      #expect(route.connectionBadge == nil)
      ui.librarySearchQueriesBySource[.KAVITA] = "salt"
      route.update(ui)
      #expect(route.connectionBadge == nil)
      ui.librarySearchQueriesBySource[.KAVITA] = nil
      ui.sourceConnectivityBySource[.KAVITA] = .Online
      route.update(ui)
      #expect(route.connectionBadge == nil)
    }
  }

  @Test func previousSceneIgnoresBothShelvesAndRestoresTheMatchingHome() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let item = book("A", source: .LOCAL)
      var ui = AppUiState(selectedSource: .LOCAL, items: [item], sourceItems: [item],
                          visibleItems: [item], libraryBrowseContextKey: "home")
      ui.libraryShelvesState.pile = [
        .init(item: item, progress: .init(label: "Half", fraction: 0.5), lastReadAtEpochMillis: 9)
      ]
      let data = Data("""
        {"context":[104,111,109,101],"filters":{"openFilterPanel":"tags","isFilterSheetOpen":true},
         "homeShelf":{"selectedTabName":"RecentlyFinished"},
         "shelf":{"kind":"ContinueReading","search":{"query":"A"},
                  "view":["ContinueReading","Progress","true","NextInSeries","Series","false",
                          "RecentlyFinished","ShelfOrder","false"]},"pending":[65]}
        """.utf8)
      let scene = try JSONDecoder().decode(LibraryScene.self, from: data)
      ui.libraryBrowseContextKey = "other"
      route.update(ui)
      scene.restore(route)
      #expect(route.home?.saved.isFilterSheetOpen == false && !route.book.isPresented)
      ui.libraryBrowseContextKey = "home"
      route.update(ui)
      scene.restore(route)
      #expect(route.home?.saved == LibraryScreenSavedState(openFilterPanel: "tags", isFilterSheetOpen: true))
      #expect(route.book.item?.id == item.id && route.pendingBook == nil)
      #expect(route.home?.input.foldPage?.front?.item == item)
      let encoded = try JSONEncoder().encode(LibraryScene(route))
      let object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
      #expect(object["homeShelf"] == nil && object["shelf"] == nil)
      #expect(scene.pileReturn == nil)
      let left = LibraryFilterState(readingStatuses: [.NOT_STARTED])
      route.pileReturn.opened(source: .LOCAL, from: left)
      let saved = try JSONEncoder().encode(LibraryScene(route))
      route.pileReturn = .init()
      ui.libraryBrowseContextKey = "another context"
      route.update(ui)
      try JSONDecoder().decode(LibraryScene.self, from: saved).restore(route)
      #expect(route.pileReturn.before(source: .LOCAL, now: .init()) == left)
    }
  }
}
