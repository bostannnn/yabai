import AppCore
import CoreModel
import FeatureLibrary
import FeatureSettings
import Testing

@testable import YabaiApp

@Suite struct SourceStartRequestRestoreTest {
  @Test func unknownSavedServerIsOmittedAndEveryKnownRequestRestoresUnchanged() throws {
    for (mode, name) in [(SourceStartMode.firstLaunch, "FirstLaunch"), (.addSource, "AddSource"),
                         (.reconnect, "Reconnect")] {
      #expect(try restoreSourceStartRequest(name + ":BOOKORBIT") == nil)
      #expect(try restoreSourceStartRequest(name + ":") == SourceStartRequest(mode: mode))
      for source in SourceType.allCases {
        let request = SourceStartRequest(mode: mode, server: source)
        #expect(request.saved == name + ":" + source.rawValue)
        #expect(try restoreSourceStartRequest(request.saved) == request)
      }
    }
    #expect(try restoreSourceStartRequest("") == nil)
  }

  @Test func malformedRequestsThrowInsteadOfTrapping() {
    #expect(throws: InvalidStartRequest.self) { try restoreSourceStartRequest("FirstLaunch") }
    #expect(throws: InvalidStartRequest.self) { try restoreSourceStartRequest("Future:LOCAL") }
  }
}

@Suite struct SourceListOrderTest {
  @Test func syncStatusServerGroupsFollowTheRailWithoutChangingTheirContents() {
    let summary = AppPendingRemoteSyncSummary(
      groups: [SourceType.KAVITA, .GRIMMORY].map {
        .init(sourceType: $0, connectivityState: .Unknown, items: [])
      })
    var expected = summary.toSyncSettingsUiState(SourceType.allCases)
    expected.sourceGroups.reverse()
    let actual = summary.toSyncSettingsUiState([.LOCAL, .GRIMMORY, .KAVITA])
    #expect(actual.sourceGroups.map(\.sourceLabel) == ["Grimmory", "Kavita"])
    #expect(expected == actual)
  }
}

@Suite struct LibraryRouteHeaderTest {
  let books = [
    ReadableItem(id: "book-1", sourceType: .KAVITA, libraryId: "k", title: "First", format: .EPUB),
    ReadableItem(id: "book-2", sourceType: .KAVITA, libraryId: "k", title: "Second", format: .EPUB),
  ]
  @Test func aSourcesHomeHasNoHeaderAndHeadsItsGridByWhatTheCatalogHolds() {
    let ui = AppUiState(selectedSource: .KAVITA, sourceItems: books)
    #expect(ui.libraryHeader() == nil)
    #expect(ui.libraryCatalogKind() == .Books)
  }

  @Test func aSearchHasNoHeader() {
    let ui = AppUiState(
      selectedSource: .KAVITA, librarySearchQueriesBySource: [.KAVITA: "salt"],
      sourceItems: books)
    #expect(ui.libraryHeader() == nil)
  }

  @Test func seriesHeaderUsesVisibleIssuesAndDisappearsDuringSearch() {
    let comic = ReadableItem(
      id: "issue", sourceType: .KAVITA, libraryId: "lib", title: "Salt", format: .CBZ)
    var ui = AppUiState(
      selectedSource: .KAVITA, items: [comic], selectedSeriesKeys: [.KAVITA: "lib::Salt"],
      visibleItems: [comic])
    #expect(ui.libraryHeader() == LibraryHeader(title: "Salt", summary: "1 issue"))
    #expect(ui.libraryCatalogKind() == nil)
    ui.librarySearchQueriesBySource[.KAVITA] = "salt"
    #expect(ui.libraryHeader() == nil)
  }
}

@Suite struct LibraryScreenTransitionTest {
  private func screen(_ source: SourceType, series: String? = nil, shelves: Bool = false)
    -> LibraryScreenKey
  {
    var ui = AppUiState(selectedSource: source)
    ui.selectedSeriesKeys[source] = series
    return libraryScreenKey(ui, shelvesOpen: shelves)
  }

  @Test func openingASeriesSlidesForwardAndLeavingItSlidesBack() {
    let root = screen(.KAVITA)
    let series = screen(.KAVITA, series: "series-1")
    #expect(libraryScreenTransition(root, series) == .forward)
    #expect(libraryScreenTransition(series, root) == .backward)
  }
  @Test func aShelfBrowserIsOneLevelBelowTheLibrary() {
    let root = screen(.LOCAL)
    let shelf = screen(.LOCAL, shelves: true)
    #expect(shelf.depth == 1)
    #expect(libraryScreenTransition(root, shelf) == .forward)
    #expect(libraryScreenTransition(shelf, root) == .backward)
  }
  @Test func switchingBetweenPeersFadesThrough() {
    let first = screen(.KAVITA, series: "lib::1")
    let second = screen(.KAVITA, series: "lib::2")
    #expect(libraryScreenTransition(first, second) == .fadeThrough)
  }
  @Test func anotherSourceFadesThroughWhateverTheDepth() {
    let series = screen(.KAVITA, series: "series-1")
    let local = screen(.LOCAL)
    #expect(libraryScreenTransition(series, local) == .fadeThrough)
    #expect(libraryScreenTransition(local, series) == .fadeThrough)
  }
  @Test func aSeriesKeyFromAnotherSourceDoesNotCount() {
    let ui = AppUiState(selectedSource: .LOCAL, selectedSeriesKeys: [.KAVITA: "series-1"])
    #expect(libraryScreenKey(ui, shelvesOpen: false).depth == 0)
  }
  @Test func seriesIdentityIsLiteral() {
    #expect(screen(.KAVITA, series: "é") != screen(.KAVITA, series: "e\u{301}"))
  }
}
