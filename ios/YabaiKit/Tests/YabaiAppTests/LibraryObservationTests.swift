@testable import AppCore
import CoreModel
import FeatureSettings
import Observation
import Synchronization
import Testing
@testable import FeatureLibrary
@testable import FeatureLibraryShelves
@testable import YabaiApp

@MainActor struct LibraryObservationTests {
  private func observe(_ read: () -> Void) -> () -> Bool {
    let flag = Mutex(false)
    withObservationTracking(read) { flag.withLock { $0 = true } }
    return { flag.withLock { $0 } }
  }

  @Test func syncProgressLeavesLibraryInputsAndPileAlone() async throws {
    try await withFrame { frame, _ in
      let publication = try AppStatePublication(factory: frame.graph.services.initial, scope: frame.graph.ownerScope)
      let book = ReadableItem(id: "one", sourceType: .KAVITA, libraryId: "l", title: "One", format: .CBZ)
      var ui = AppUiState(selectedSource: .KAVITA, items: [book], hydratedSources: [.KAVITA],
                          sourceItems: [book], visibleItems: [book])
      ui.connections[.KAVITA]?.hasStoredSession = true
      ui.coldStartOrderedItemIdsBySource[.KAVITA] = [book.id]
      ui.selectedLibraryFilterFacets.authors = ["Ada"]
      ui.libraryShelvesState.pile = [.init(item: book, progress: nil, lastReadAtEpochMillis: 1)]
      frame.update(ui)
      let home = try #require(frame.library.home)
      let page = try #require(home.input.foldPage)
      @MainActor func deliver(_ change: (inout AppUiState) -> Void, at location: SourceLocation = #_sourceLocation) {
        let revision = home.revision
        change(&ui)
        frame.update(ui)
        #expect(home.revision == revision + 1, sourceLocation: location)
      }
      deliver {
        $0.connections[.KAVITA]?.isConnecting = true
        $0.connections[.KAVITA]?.activeAction = .fastSync
      }
      #expect(home.input.refreshAction?.refreshing == true)
      publication.publish(ui)
      let revision = home.revision
      var reports = 0, inputs = 0, piles = 0
      for step in 1...100 {
        let report = observe { _ = publication.routeState }
        let input = observe { _ = home.input }
        let pile = observe { _ = page.books }
        var connection = ui.connection(.KAVITA)
        connection.syncProgressFraction = Float(step) / 100
        connection.syncProgressLabel = "Loaded \(step)"
        ui = ui.withConnection(.KAVITA, connection)
        publication.publish(ui)
        if report() { reports += 1 }
        frame.update(publication.routeState)
        if input() { inputs += 1 }
        if pile() { piles += 1 }
      }
      #expect(reports == 100)
      #expect(home.revision - revision == 0, "Revisions: \(home.revision - revision)")
      #expect(inputs == 0, "Input replacements: \(inputs)")
      #expect(piles == 0, "Pile assignments: \(piles)")

      let covers = observe { _ = frame.generation }
      frame.graph.owner.clearCachedCovers(.KAVITA)
      frame.generation = frame.graph.owner.coverResetGeneration.value
      #expect(covers())
      #expect(home.revision == revision)
      deliver {
        $0.connections[.KAVITA]?.isError = true
        $0.connections[.KAVITA]?.catalogRefreshFailed = true
      }
      #expect(home.input.catalogRefreshFailed)
      deliver { $0.items[0].title = "Renamed" }
      deliver { $0.visibleItems = [] }
      #expect(home.input.items.isEmpty)
      deliver { $0.selectedLibraryFilterFacets.authors = ["Mira"] }
      #expect(home.input.filterFacets.authors == ["Mira"])
      deliver { $0.libraryShelvesState.pile = [] }
      #expect(page.books.isEmpty)
      deliver { $0.libraryFiltersBySource[.KAVITA] = .init(formats: [.CBZ]) }
      #expect(home.input.filters.formats.contains(.CBZ))
      deliver { $0.librarySortsBySource[.KAVITA] = .AUTHOR }
      #expect(home.input.sortMode == .AUTHOR)
      deliver { $0.locallyAvailableRemoteItemIds = [book.id] }
      #expect(home.input.actionContext.locallyAvailableItemIds.contains(book.id))
      deliver { $0.downloadingRemoteItemIds = [book.id] }
      deliver { $0.downloadedRemoteItemIds = [book.id] }
      deliver { $0.connections[.KAVITA]?.isConnecting = false }
      #expect(home.input.refreshAction?.refreshing == false)
      ui.selectedSource = .LOCAL
      frame.update(ui)
      #expect(frame.library.home?.input.source == .LOCAL)
    }
  }

  @Test func checkingHoldsOnlyTheCurrentSourcesLastAnswer() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      var ui = AppUiState(selectedSource: .KAVITA, sourceConnectivityBySource: [.KAVITA: .Offline])
      route.update(ui)
      #expect(route.itemActions().sourceUnreachable)
      ui.sourceConnectivityBySource[.KAVITA] = .Checking
      route.update(ui)
      #expect(route.itemActions().sourceUnreachable)
      ui.selectedSource = .GRIMMORY
      ui.sourceConnectivityBySource[.GRIMMORY] = .Checking
      route.update(ui)
      #expect(!route.itemActions().sourceUnreachable)
      #expect(route.home?.input.onlineCoverSources == [])
      ui.sourceConnectivityBySource[.GRIMMORY] = .Online
      route.update(ui)
      #expect(!route.itemActions().sourceUnreachable)
      #expect(route.home?.input.onlineCoverSources == [.GRIMMORY])
    }
  }

  @Test func viewportAndReadingLeaveLibraryInputsAlone() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let first = ReadableItem(id: "first", sourceType: .LOCAL, libraryId: "l", title: "First", format: .EPUB)
      let second = ReadableItem(id: "second", sourceType: .LOCAL, libraryId: "l", title: "Second", format: .EPUB)
      var ui = AppUiState(selectedSource: .LOCAL, selectedItemId: first.id, activeReader: .EPUB,
                          items: [first, second], sourceItems: [first, second],
                          visibleItems: [first], libraryBrowseContextKey: "reading")
      frame.update(ui)
      let home = try #require(route.home)
      let revision = home.revision
      let grid = observe {
        _ = home.itemCount
        _ = home.leadingCount
        _ = home.effectiveContext
        _ = home.paging?.pages
        _ = home.input.items
      }
      let tile = observe {
        _ = LibraryGridCellModel(item: first, state: home, context: home.effectiveContext)
      }
      let page = try #require(home.input.foldPage)
      let pile = observe {
        _ = page.words
        _ = home.pileActions(for: first, details: page.showDetails)
      }
      let selection = observe { _ = route.ui.selectedItem }
      for offset in 1...20 {
        home.reportViewport(position: .init(index: 1, offset: offset), visible: [1], scrolling: true)
      }
      home.reportViewport(position: .init(index: 1, offset: 20), visible: [1], scrolling: false)
      #expect(frame.graph.owner.libraryScrollPositionFor("reading") == .init(index: 1, offset: 20))
      #expect(!grid() && !tile() && !pile())
      ui.progressByItemId[first.id] = .init(label: "30%", fraction: 0.3)
      frame.update(ui)
      ui.journalSnapshot.monthStats.pagesRead += 1
      frame.update(ui)
      ui.pendingRemoteSyncSummary.groups = [.init(sourceType: .KAVITA, connectivityState: .Offline, items: [])]
      frame.update(ui)
      #expect(home.revision == revision)
      #expect(!grid() && !tile() && !pile() && !selection())
      ui.visibleItems = [second]
      frame.update(ui)
      #expect(grid() && tile() && pile())
      #expect(home.item(at: 0) == second)
      let selected = observe { _ = route.ui.selectedItem }
      ui.selectedItemId = second.id
      frame.update(ui)
      #expect(selected() && route.ui.selectedItem == second)
      ui.journalSnapshot.monthStats.pagesRead += 1
      frame.update(ui)
      ui.activeReader = nil
      frame.update(ui)
      #expect(route.ui.journalSnapshot == ui.journalSnapshot)
    }
  }

  @Test func selectedBookFollowsLiteralFirstMatchAndLiveFallback() {
    var first = ReadableItem(id: "é", sourceType: .LOCAL, libraryId: "l", title: "First", format: .EPUB)
    var other = first
    other.id = "e\u{301}"
    other.title = "Other"
    var fallback = first
    fallback.title = "Fallback"
    var ui = AppUiState(selectedItemId: first.id, activeReader: .EPUB,
                        items: [other, first, fallback], selectedReaderItem: fallback)
    let original = ui
    #expect(ui.isReading && ui.selectedItem == first)
    first.title = "Changed"
    ui.items[1] = first
    #expect(ui.selectedItem == first)
    ui.items = [other]
    #expect(ui.selectedItem == fallback && ui.isReading)
    ui.selectedReaderItem = nil
    #expect(ui.selectedItem == nil && !ui.isReading)
    ui.selectedReaderItem = other
    #expect(ui.selectedItem == nil && !ui.isReading)
    ui.selectedItemId = other.id
    #expect(ui.selectedItem == other && ui.isReading)
    ui.selectedItemId = nil
    #expect(ui.selectedItem == nil && !ui.isReading)
    #expect(original.selectedItem?.title == "First")
  }
}
