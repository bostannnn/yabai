@testable import AppCore
import CoreDatabase
import CoreModel
import FeatureLibrary
import SwiftUI
import Testing
import YabaiUI

@testable import YabaiApp

@MainActor @Suite(.serialized) struct NavigationReliabilityTests {
  private func book(_ name: String, format: FormatType = .EPUB) -> ReadableItem {
    .init(id: name, sourceType: .KAVITA, libraryId: "lib", title: name, format: format)
  }

  private func install(_ books: [ReadableItem], in frame: PhoneFrame) async throws {
    let graph = frame.graph
    graph.owner.openLibrarySource(.KAVITA)
    try await graph.stores.remoteCatalog.replaceSourceCatalog(
      sourceType: .KAVITA,
      libraries: [
        .init(id: "lib", sourceType: "KAVITA", title: "Test", remoteId: "1", contentType: "BOOKS")
      ], items: books.map { $0.toEntity(updatedAtEpochMillis: 1) }, syncGroups: [])
    try await eventually {
      graph.owner.uiState.selectedSource == .KAVITA && graph.owner.uiState.items.count == books.count
    }
    frame.update(graph.owner.uiState)
  }

  /// A server's comic needs the server. These tests need only the app's own account of what is open.
  private func read(_ item: ReadableItem, in frame: PhoneFrame) throws {
    let owner = frame.graph.owner
    let publication = try #require(Mirror(reflecting: owner).descendant("state") as? AppStatePublication)
    publication.change {
      $0.selectedItemId = item.id
      $0.selectedReaderItem = item
      $0.activeReader = item.format
    }
    #expect(owner.routeState.isReading)
    frame.update(owner.uiState)
  }

  @Test func librarySubmitCannotOpenThePreviousQuery() async throws {
    try await withFrame { frame, _ in
      try await install([book("Salt"), book("Mountain")], in: frame)
      let owner = frame.graph.owner
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("salt")
      try await eventually {
        frame.updateSearch(owner.uiState)
        return panel.shown.map(\.id) == ["Salt"]
      }
      panel.setQuery("no match here")
      panel.submit()
      // Return arrives before the asynchronous projection for the new query.
      #expect(!panel.isClosing)
      try await eventually { panel.shown.isEmpty }
      #expect(!panel.isClosing && !owner.uiState.isReading)
      frame.cancelSearch()
      #expect(owner.uiState.selectedLibrarySearchQuery.isEmpty)
    }
  }

  @Test func displacedSearchCannotReplayShowAllOrHideTheNewPanel() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      frame.select(.journal)
      frame.select(.search)
      let old = try #require(frame.search)
      old.setQuery("mountain")
      old.leave(.ShowAll)
      frame.select(.settings)
      #expect(frame.tab == .settings && owner.uiState.selectedLibrarySearchQuery.isEmpty)
      frame.select(.search)
      let replacement = try #require(frame.search)
      old.finishClosing()
      #expect(frame.search === replacement && owner.uiState.topLevel == .Settings)
      owner.onTopLevelSelected(.Journal)
      frame.update(owner.uiState)
      #expect(frame.tab == .journal && !replacement.controller.isOpen)
    }
  }

  @Test func delayedDismissalDoesNotJumpBackFromAnotherTab() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      frame.select(.journal)
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("uncommitted")
      panel.leave(.ShowAll)
      owner.onTopLevelSelected(.Settings)
      panel.finishClosing()
      #expect(frame.search == nil && owner.uiState.topLevel == .Settings)
      #expect(owner.uiState.selectedLibrarySearchQuery.isEmpty)
    }
  }

  @Test func librarySearchClearsAndIgnoresLateEventsAfterReopening() async throws {
    try await withFrame { frame, _ in
      try await install([book("Salt"), book("Mountain")], in: frame)
      let home = try #require(frame.library.home)
      frame.select(.search)
      let old = try #require(frame.search)
      old.setQuery("mountain")
      #expect(old.query == "mountain")
      frame.select(.library)
      #expect(frame.library.home === home && old.query.isEmpty && !old.controller.isOpen)
      old.setQuery("stale")
      #expect(old.query.isEmpty)
      frame.select(.search)
      let current = try #require(frame.search)
      old.setQuery("stale")
      #expect(current !== old && current.query.isEmpty)
      frame.select(.library)
      frame.select(.search)
      current.setQuery("stale")
      #expect(frame.search?.query == "")
      frame.select(.library)
      #expect(home.input.foldPage != nil)
    }
  }

  @Test func nativeListSearchAlsoRejectsLateFieldEvents() async throws {
    try await withFrame { frame, _ in
      frame.select(.lists)
      frame.select(.search)
      let field = frame.nativeSearchQuery
      field.wrappedValue = "mountain"
      #expect(frame.library.lists.state.searchQuery == "mountain")
      frame.select(.lists)
      field.wrappedValue = "late"
      #expect(frame.library.lists.state.searchQuery.isEmpty)
      frame.select(.search)
      field.wrappedValue = "stale"
      #expect(frame.nativeSearchQuery.wrappedValue.isEmpty)
    }
  }

  @Test func pendingPageOnlyResolvesInTheRequestedLibrary() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      var ui = route.ui
      ui.selectedSource = .KAVITA
      route.pendingBook = .init(id: "Salt", source: .KAVITA, downloads: false)
      route.update(ui)
      #expect(route.pendingBook != nil)
      ui.selectedSource = .LOCAL
      ui.items = [book("Salt")]
      route.update(ui)
      #expect(!route.book.isPresented && route.pendingBook == nil)
      ui.selectedSource = .KAVITA
      route.update(ui)
      #expect(!route.book.isPresented)
      route.pendingBook = .init(id: "Salt", source: .KAVITA, downloads: false)
      route.update(ui)
      #expect(route.book.item?.id == "Salt" && route.pendingBook == nil)
    }
  }

  @Test func savedPageCannotCoverAnActiveReaderOrReplaceANewerRequest() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      var ui = route.ui
      ui.selectedSource = .KAVITA
      ui.items = [book("Salt"), book("Mountain")]
      route.update(ui)
      route.book.open(book("Salt"))
      let scene = LibraryScene(route)
      route.book.close()
      ui.activeReader = .EPUB
      ui.selectedItemId = "Mountain"
      route.update(ui)
      scene.restore(route)
      #expect(!route.book.isPresented)
      ui.activeReader = nil
      ui.selectedItemId = nil
      route.update(ui)
      route.pendingBook = .init(id: "Mountain", source: .KAVITA, downloads: false)
      scene.restore(route)
      #expect(!route.book.isPresented)
      route.update(ui)
      #expect(route.book.item?.id == "Mountain")
    }
  }

  @Test func eachTabHasOneListOfOpenPages() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let issue = book("Salt", format: .CBZ)
      try await install([issue], in: frame)
      #expect(frame.pages(.library).isEmpty)
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      // The page of a series is pushed once it is made.
      #expect(frame.pages(.library).isEmpty)
      frame.update(owner.uiState)
      #expect(frame.pages(.library) == [.series])
      try read(issue, in: frame)
      #expect(frame.pages(.library) == [.series, .reader])
      #expect(frame.path(.library).wrappedValue.count == 2)
      frame.select(.journal)
      frame.update(owner.uiState)
      #expect(!frame.pages(.library).contains(.reader))
    }
  }

  @Test func aPageThatSlidOffStaysOffWhileTheAppClosesIt() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let issue = book("Salt", format: .CBZ)
      try await install([issue], in: frame)
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      try read(issue, in: frame)
      #expect(frame.pages(.library) == [.series, .reader])

      var path = frame.path(.library).wrappedValue
      path.removeLast()
      frame.path(.library).wrappedValue = path
      #expect(frame.pages(.library) == [.series])
      try await eventually { !owner.uiState.isReading }
      frame.update(owner.uiState)
      #expect(frame.pages(.library) == [.series])

      frame.path(.library).wrappedValue = NavigationPath()
      #expect(frame.pages(.library).isEmpty)
      try await eventually { !owner.uiState.isSeriesBrowseActive }
      #expect(frame.pages(.library).isEmpty)
      frame.update(owner.uiState)
      // Reported again by the stack, with nothing left to close.
      frame.path(.library).wrappedValue = NavigationPath()
      #expect(frame.tab == .library && frame.pages(.library).isEmpty)

      // The next one is not mistaken for the page that slid off.
      try read(issue, in: frame)
      try await eventually { frame.pages(.library) == [.reader] }
    }
  }

  @Test func settingsPagesCloseOneAtATime() async throws {
    try await withFrame { frame, _ in
      frame.select(.settings)
      frame.page = .sourceDetail(.KAVITA, .account)
      #expect(frame.pages(.settings) == [.settings(.page), .settings(.child)])
      frame.keep(1, in: .settings)
      #expect(frame.page == .source(.KAVITA) && frame.pages(.settings) == [.settings(.page)])
      frame.keep(0, in: .settings)
      #expect(frame.page == nil && frame.pages(.settings).isEmpty)
      frame.page = .license("Manrope")
      frame.keep(0, in: .settings)
      #expect(frame.page == nil)
      // A page that is gone reports it once more after another one has opened.
      frame.page = .theme
      frame.keep(1, in: .settings)
      #expect(frame.page == .theme)
    }
  }

  @Test func seriesDetailsSurviveIssueProjectionAndReturnToTheSameGrid() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let route = frame.library
      let issue = book("Salt", format: .CBZ)
      try await install([issue], in: frame)
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      frame.update(owner.uiState)
      let grid = try #require(route.series)
      try await eventually { grid.series != nil }
      let details = try #require(grid.series)
      route.book.open(details)
      route.updateBooks()
      #expect(route.book.item?.id == details.id)
      route.book.showRelated(issue)
      route.updateBooks()
      route.book.back()
      #expect(route.book.item?.id == details.id)
      route.book.openPrimary()
      #expect(!route.book.isPresented && owner.uiState.isSeriesBrowseActive)
      #expect(route.series === grid)
    }
  }

  @Test func downloadsBrowseLeavesSeriesOnTheSameSourceWhileCloseKeepsIt() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let route = frame.library
      let issue = book("Salt", format: .CBZ)
      try await install([issue], in: frame)
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      frame.update(owner.uiState)
      owner.showDownloadsSheet()
      owner.hideDownloadsSheet()
      #expect(owner.uiState.isSeriesBrowseActive)
      owner.showDownloadsSheet()
      let origin = route.key
      route.book.open(issue)
      route.pendingBook = .init(id: issue.id, source: .KAVITA, downloads: false)
      owner.hideDownloadsSheet()
      route.browseFromDownloads(origin)
      try await eventually { !owner.uiState.isSeriesBrowseActive }
      frame.update(owner.uiState)
      #expect(owner.uiState.selectedSource == .KAVITA && frame.tab == .library)
      #expect(!owner.isDownloadsSheetVisible && route.home != nil)
      #expect(route.pendingBook == nil && !route.book.isPresented)
      #expect(route.key.seriesKey == nil && route.leaveSeries() == nil)
    }
  }

  @Test func downloadsBrowseCannotPopASubsequentSeriesOrChangeTabs() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let issue = book("Salt", format: .CBZ)
      try await install([issue], in: frame)
      let origin = frame.library.key
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [issue]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      frame.library.browseFromDownloads(origin)
      #expect(owner.uiState.isSeriesBrowseActive)
      frame.update(owner.uiState)
      let series = frame.library.key
      frame.select(.journal)
      frame.library.browseFromDownloads(series)
      #expect(frame.tab == .journal && owner.uiState.isSeriesBrowseActive)
    }
  }

  @Test func queuedBackOnlyPopsTheSeriesThatRequestedIt() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      let first = book("Salt", format: .CBZ)
      let second = book("Mountain", format: .CBZ)
      try await install([first, second], in: frame)
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Salt", issues: [first]))
      try await eventually { owner.uiState.isSeriesBrowseActive }
      frame.update(owner.uiState)
      let back = try #require(frame.library.leaveSeries())
      owner.onItemSelected(
        try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "lib::Mountain", issues: [second]))
      try await back.value
      #expect(owner.uiState.selectedSeriesKeys[.KAVITA] == "lib::Mountain")
      frame.update(owner.uiState)
      let current = try #require(frame.library.leaveSeries())
      try await current.value
      try await eventually { !owner.uiState.isSeriesBrowseActive }
    }
  }
}
