import AppCore
import CoreModel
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
