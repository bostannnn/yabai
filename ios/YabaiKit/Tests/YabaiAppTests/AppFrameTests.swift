import AppCore
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureSettings
import Foundation
import SwiftUI
import PreferencesTestSupport
import Testing

@testable import YabaiApp
@testable import YabaiUI

@MainActor func withFrame(_ check: (PhoneFrame, URL) async throws -> Void) async throws {
  let box = Sandbox()
  let graph = try await YabaiAppGraph(configuration: box.config)
  defer { graph.cancel() }
  try await graph.start()
  try await eventually {
    graph.stores.documents.isHydratedFlow.value && graph.stores.sessions.isHydratedFlow.value
  }
  let frame = PhoneFrame(graph: graph, start: SourceStartRoute(preferences: nil))
  try await check(frame, box.directory)
  try await stop(graph)
}

@MainActor @Suite struct AppFrameTests {
  @Test func concurrentRootsBuildAndStartOnceAndFollowLiveTheme() async throws {
    let box = Sandbox()
    let bootstrap = AppBootstrap()
    var builds = 0
    var starts = 0
    @MainActor func appear() async {
      await bootstrap.load(
        build: {
          builds += 1
          return try await YabaiAppGraph(configuration: box.config)
        },
        start: { graph in
          starts += 1
          #expect(bootstrap.theme == graph.startupTheme)
          try await graph.start()
        })
    }
    let first = Task { @MainActor in await appear() }
    await appear()
    await first.value
    await appear()
    let graph = try #require(bootstrap.graph)
    defer { graph.cancel() }
    #expect(builds == 1 && starts == 1 && bootstrap.ready)
    graph.owner.onThemeModeSelected(.graphite)
    try await eventually { bootstrap.theme == .graphite }
    graph.owner.onThemeModeSelected(.paper)
    try await eventually { bootstrap.theme == .paper }
    try await stop(graph)
  }

  @Test func bootstrapFailureDoesNotRetryOrStart() async {
    let bootstrap = AppBootstrap()
    await bootstrap.load(
      build: { throw CocoaError(.fileReadNoPermission) },
      start: { _ in Issue.record("Started after failed construction") })
    #expect(bootstrap.failed && !bootstrap.ready && bootstrap.graph == nil)
    await bootstrap.load(build: {
      Issue.record("Retried")
      throw CocoaError(.fileReadNoPermission)
    })
  }

  @Test func libraryMarqueeVisibilityFollowsSheetsAndTabs() async throws {
    try await withFrame { frame, _ in
      frame.start.finish()
      frame.select(.library)
      try await eventually { frame.tab == .library }
      #expect(frame.libraryMarqueesEnabled)
      frame.graph.owner.showDownloadsSheet()
      #expect(!frame.libraryMarqueesEnabled)
      frame.graph.owner.hideDownloadsSheet()
      #expect(frame.libraryMarqueesEnabled)
      frame.library.book.open(.init(
        id: "a", sourceType: .LOCAL, libraryId: "l", title: "First", format: .PDF))
      #expect(!frame.libraryMarqueesEnabled)
      frame.library.book.close()
      #expect(frame.libraryMarqueesEnabled)
      frame.select(.journal)
      try await eventually { frame.tab == .journal }
      #expect(!frame.libraryMarqueesEnabled)
    }
  }

  @Test func libraryReselectIssuesInstantScrollOnlyForAnAlreadySelectedLibrary() async throws {
    try await withFrame { frame, _ in
      let tabs = AppTabBar(
        selection: Binding(get: { frame.tab }, set: frame.select), query: .constant(""),
        onLibraryReselected: frame.reselectLibrary,
        library: { EmptyView() }, lists: { EmptyView() }, journal: { EmptyView() },
        settings: { EmptyView() }, search: { _ in EmptyView() })
      let screen = try #require(frame.library.home)
      screen.reportViewport(position: .init(index: 105, offset: 70), visible: [105], scrolling: false)
      let previous = screen.scrollCommand
      tabs.tabSelection.wrappedValue = .journal
      try await eventually { frame.tab == .journal }
      tabs.tabSelection.wrappedValue = .journal
      tabs.tabSelection.wrappedValue = .library
      try await eventually { frame.tab == .library }
      #expect(screen.scrollCommand == previous)
      tabs.tabSelection.wrappedValue = .library
      let first = try #require(screen.scrollCommand)
      #expect(first != previous && !first.animated && first.position == .init())
      tabs.tabSelection.wrappedValue = .library
      #expect(screen.scrollCommand?.serial == first.serial + 1)
    }
  }

  @Test func ownerAndTabSelectionFollowOneAnother() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      for (tab, destination) in [
        (AppTab.lists, TopLevelDestination.Lists), (.journal, .Journal),
        (.settings, .Settings), (.library, .Library),
      ] {
        frame.select(tab)
        try await eventually { owner.uiState.topLevel == destination }
        owner.onTopLevelSelected(.Library)
        try await eventually { frame.tab == .library }
        owner.onTopLevelSelected(destination)
        try await eventually { frame.tab == tab }
      }
      frame.select(.settings)
      try await eventually { frame.tab == .settings }
      frame.select(.search)
      #expect(frame.tab == .search && owner.uiState.topLevel == .Settings)
      frame.cancelSearch()
      #expect(frame.tab == .settings)
      frame.select(.journal)
      try await eventually { frame.tab == .journal }
      frame.select(.search)
      frame.search?.setQuery("book")
      frame.search?.leave(.ShowAll)
      frame.search?.finishClosing()
      try await eventually { frame.tab == .library }
    }
  }

  @Test func firstLaunchWaitsForSessionsAndFinishingPersists() throws {
    let suite = temporarySuiteName()
    let preferences = try #require(UserDefaults(suiteName: suite))
    defer { removeTemporarySuite(suite) }
    var empty = AppUiState()
    let start = SourceStartRoute(preferences: preferences)
    start.resolve(empty)
    #expect(!start.resolved && start.request == nil)
    for source in [SourceType.KAVITA, .GRIMMORY] {
      empty = empty.withConnection(source, .init(source: source, isSessionKnown: true))
    }
    let existing = SourceStartRoute(preferences: preferences)
    existing.resolve(empty.withConnection(.KAVITA, .init(source: .KAVITA, hasStoredSession: true)))
    #expect(existing.resolved && existing.request == nil)
    start.resolve(empty)
    #expect(start.request == .init(mode: .firstLaunch))
    start.finish()
    #expect(start.request == nil && preferences.bool(forKey: "done"))
    let next = SourceStartRoute(preferences: preferences)
    next.resolve(empty)
    #expect(next.request == nil && next.resolved)
  }

  @Test func reconnectRestoresRequestAndReplacesOnlyStaleSuccess() async throws {
    let request = SourceStartRequest(mode: .reconnect, server: .KAVITA)
    #expect(SourceStartRoute(preferences: nil, saved: request.saved).request == request)
    try await withFrame { frame, _ in
      var entry = try #require(frame.servers(settings: false).first { $0.sourceType == .KAVITA })
      entry.connection.hasStoredSession = true
      entry.connection.message = "Library synced."
      entry.connection.baseUrl = "https://books.example"
      entry.connection.backupBaseUrl = ""
      #expect(entry.forRequest(request).connection.message == nil)
      entry.connection.backupBaseUrl = "http://backup.example"
      #expect(entry.forRequest(request).connection.message == "HTTP is not encrypted. Use HTTPS when possible.")
      #expect(entry.forRequest(.init(mode: .addSource)).connection == entry.connection)
      entry.connection.isError = true
      #expect(entry.forRequest(request).connection == entry.connection)
    }
  }

  @Test func launchAndSettingsUseLiveServerValuesAndFastSyncOnlyOnKavita() async throws {
    try await withFrame { frame, _ in
      try await eventually {
        frame.start.resolve(frame.graph.owner.uiState)
        return frame.start.resolved
      }
      #expect(frame.start.request == .init(mode: .firstLaunch))
      let entries = frame.servers(settings: true)
      #expect(entries.map(\.sourceType) == [.KAVITA, .GRIMMORY])
      #expect(entries.first?.actions.onFastSync != nil && entries.last?.actions.onFastSync == nil)
      entries.first?.actions.onUsernameChanged("first")
      entries.first?.actions.onUsernameChanged("second")
      try await eventually { frame.servers(settings: false).first?.connection.username == "second" }
    }
  }

  @Test func syncNoticeShowsOncePerIDWithTheOwnersRetry() async throws {
    try await withFrame { frame, _ in
      var ui = frame.graph.owner.uiState
      ui.progressSyncNotice = .init(id: 7, message: "Failed", reason: "Offline")
      frame.update(ui)
      let first = try #require(frame.graph.toasts.current)
      #expect(first.message.actionLabel == "Retry" && first.message.supportingText == "Offline")
      frame.update(ui)
      #expect(frame.graph.toasts.current?.id == first.id)
      ui.progressSyncNotice = .init(id: 8, message: "Failed", canRetry: false)
      frame.update(ui)
      #expect(frame.graph.toasts.current?.id != first.id)
      #expect(frame.graph.toasts.current?.message.onAction == nil)
    }
  }

  @Test func refreshAndWarmupFollowTheirVisibilityGates() {
    var ui = AppUiState(selectedSource: .KAVITA)
    let warmup = AppJournalWarmup()
    #expect(!warmup.shouldCollect(ui, foreground: true))
    #expect(ui.refreshSource(active: true, downloads: false) == nil)
    ui = ui.withConnection(.KAVITA, .init(source: .KAVITA, hasStoredSession: true))
    #expect(ui.refreshSource(active: true, downloads: false) == .KAVITA)
    #expect(ui.refreshSource(active: false, downloads: false) == nil)
    #expect(ui.refreshSource(active: true, downloads: true) == nil)
    ui.topLevel = .Journal
    #expect(ui.refreshSource(active: true, downloads: false) == nil)
    #expect(warmup.shouldCollect(ui, foreground: true))
    warmup.warm = true
    ui.topLevel = .Library
    #expect(warmup.shouldCollect(ui, foreground: true))
    #expect(!warmup.shouldCollect(ui, foreground: false))
    ui.readerCompletionState = .init(itemId: "a", nextItemId: nil)
    #expect(ui.refreshSource(active: true, downloads: false) == nil)
  }

  @Test func downloadsRefreshOnCatalogReplacementAndOpenTheNestedPage() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      var ui = route.ui
      let revision = route.itemsRevision
      ui.items = [.init(id: "a", sourceType: .LOCAL, libraryId: "l", title: "First", format: .PDF)]
      ui.selectedSource = .LOCAL
      route.pendingBook = .init(id: "a", source: .LOCAL, downloads: true)
      route.update(ui)
      #expect(route.itemsRevision != revision && route.downloadBook.item?.title == "First")
      #expect(!route.book.isPresented)
      let loaded = route.itemsRevision
      route.update(ui)
      #expect(route.itemsRevision == loaded)
      ui.items[0].title = "Renamed"
      route.update(ui)
      #expect(route.itemsRevision != loaded && route.downloadBook.item?.title == "Renamed")
      ui.items = []
      route.update(ui)
      #expect(!route.downloadBook.isPresented)
      #expect(
        DownloadsButton(state: .init(activeCount: 2, hasFailed: true), open: {}).label
          == "Downloads, 2 downloading")
      #expect(
        DownloadsButton(state: .init(hasFailed: true), open: {}).label
          == "Downloads, a download failed")
    }
  }

  @Test func librarySceneRestoresOnlyAvailableSelectionAndMatchingBooks() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      var ui = route.ui
      let books = ["a", "b"].map {
        ReadableItem(id: $0, sourceType: .KAVITA, libraryId: "l", title: $0, format: .PDF)
      }
      ui.selectedSource = .KAVITA
      ui.libraryBrowseContextKey = "k"
      ui.items = books
      ui.sourceItems = books
      ui.visibleItems = books
      ui.remoteDownloadActionAvailability = .init(downloadableItemIds: ["a", "b"])
      route.update(ui)
      let screen = try #require(route.home)
      screen.startSelection()
      screen.selectAll()
      #expect(screen.selectedIds == ["a", "b"])
      let data = try JSONEncoder().encode(LibraryScene(route))
      let saved = try JSONDecoder().decode(LibraryScene.self, from: data)
      screen.closeSelection()
      ui.remoteDownloadActionAvailability.activeDownloadingItemIds = ["a"]
      route.update(ui)
      saved.restore(route)
      #expect(route.home?.selectedIds == ["b"])
      route.home?.closeSelection()
      route.book.open(books[0])
      let detail = LibraryScene(route)
      route.book.close()
      detail.restore(route)
      #expect(route.book.item?.id == "a")
      route.book.close()
      ui.libraryBrowseContextKey = "other"
      route.update(ui)
      detail.restore(route)
      #expect(!route.book.isPresented)
    }
  }

  @Test func allBooksAndSeriesStartWithLargeCoversAt393Points() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let issue = ReadableItem(
        id: "1", sourceType: .KAVITA, libraryId: "lib", title: "Salt", format: .CBZ)
      var ui = AppUiState(selectedSource: .KAVITA)
      ui.items = [issue]
      ui.sourceItems = [issue]
      ui.hydratedSources = [.KAVITA]
      ui.visibleItems = [issue]
      route.update(ui)
      let home = try #require(route.home)
      ui.selectedSeriesKeys[.KAVITA] = "lib::Salt"
      route.update(ui)
      let series = try #require(route.series)
      let width = 393 - Float(AppLayout.gutter * 2)
      for screen in [home, series.screen] {
        #expect(screen.input.gridCellSizeDp == LibraryCoverSize.Large.cellSizeDp)
        let columns = try libraryGridColumns(
          availableWidth: width, metrics: .init(cellSizeDp: screen.input.gridCellSizeDp), pixelsPerPoint: 3)
        #expect(columns.count == 2)
      }
      ui.libraryGridCellSizeDp = LibraryCoverSize.Small.cellSizeDp
      route.update(ui)
      let updated = try #require(route.series)
      #expect(updated.screen.input.gridCellSizeDp == LibraryCoverSize.Small.cellSizeDp)
      let small = try libraryGridColumns(
        availableWidth: width, metrics: .init(cellSizeDp: updated.screen.input.gridCellSizeDp), pixelsPerPoint: 3)
      #expect(small.count == 3)
    }
  }

  @Test func restoredSeriesWaitsForIssuesThenKeepsItsScreenAcrossSearch() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      var ui = AppUiState(selectedSource: .KAVITA, selectedSeriesKeys: [.KAVITA: "lib::Salt"])
      route.update(ui)
      let pending = try #require(route.series)
      let screen = pending.screen
      #expect(pending.page.isLoading && screen.loading && screen.itemCount == 0)
      #expect(screen.input.foldPage === pending.page)
      screen.shelves.hidden = true
      let issue = ReadableItem(
        id: "1", sourceType: .KAVITA, libraryId: "lib", title: "Salt", format: .CBZ)
      ui.items = [issue]
      ui.sourceItems = [issue]
      ui.hydratedSources = [.KAVITA]
      ui.visibleItems = [issue]
      route.update(ui)
      let series = try #require(route.series)
      try await eventually { series.page.front?.item.id == issue.id }
      #expect(series === pending && series.screen === screen && series.issues == [issue])
      #expect(series.series?.title == "Salt")
      #expect(screen.input.foldPage === pending.page && screen.itemCount == 1)
      ui.librarySearchQueriesBySource[.KAVITA] = "salt"
      route.update(ui)
      #expect(series === route.series && series.screen.input.foldPage === pending.page)
      #expect(route.clearSearch != nil)
      ui.selectedSeriesKeys[.KAVITA] = nil
      route.update(ui)
      #expect(route.home != nil && route.series == nil)
      #expect(route.home?.shelves.hidden == true)
    }
  }

  @Test func restoringASceneKeepsAddSourceButRechecksFirstLaunch() {
    let add = SourceStartRoute(preferences: nil, saved: "AddSource:KAVITA")
    #expect(add.request == .init(mode: .addSource, server: .KAVITA))
    let existing = SourceStartRoute(preferences: nil, saved: "FirstLaunch:")
    existing.resolve(
      AppUiState().withConnection(.KAVITA, .init(source: .KAVITA, hasStoredSession: true)))
    #expect(existing.resolved && existing.request == nil)
  }

  @Test func readerTeardownSavesTheFinalNoteOnlyOnce() throws {
    let host = FinishedPresentation()
    var events: [String] = []
    host.show("book") {
      .init(onSave: { _, text in events.append(text) }, onClose: { _ in events.append("closed") })
    }
    let sheet = try #require(host.current("book"))
    sheet.review.reviewText = " note "
    host.retainOnly("book")
    host.show("book") {
      Issue.record("Recreated sheet for the same item")
      return sheet
    }
    #expect(events.isEmpty)
    host.retainOnly(nil)
    sheet.didDismiss()
    #expect(events == [" note ", "closed"])
    #expect(host.current("book") == nil)
  }

  @Test func finishedUsesRetainedBookAndNextInList() throws {
    let current = ReadableItem(
      id: "a", sourceType: .LOCAL, libraryId: "l", title: "First", format: .PDF)
    let next = ReadableItem(
      id: "b", sourceType: .LOCAL, libraryId: "l", title: "Second", format: .PDF)
    var ui = AppUiState(
      selectedItemId: current.id, activeReader: .PDF, items: [next], selectedReaderItem: current)
    ui.readerCompletionState = .init(itemId: current.id, nextItemId: next.id)
    ui.readerListContext = .init(listId: "id", title: "Order", itemIds: ["a", "b"])
    let finished = try #require(FinishedBook(ui: ui))
    #expect(finished.reference.itemId == "a")
    #expect(finished.fromList && finished.next?.label == "Up next in Order · 2 of 2")
    ui.readerListContext = nil
    #expect(FinishedBook(ui: ui)?.next?.label == "Up next")
  }
}

@MainActor @Suite struct LibraryTopBarSearchTest {
  @Test func searchModeSupportsOpenClearAndClose() async throws {
    try await withFrame { frame, _ in
      #expect(frame.search == nil)
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("akira")
      #expect(panel.query == "akira")
      panel.setQuery("")
      #expect(panel.query.isEmpty && panel.controller.isOpen)
      frame.cancelSearch()
      #expect(!panel.controller.isOpen && frame.search == nil)
    }
  }

  @Test func existingSourceSearchStartsInSearchMode() {
    let title = "The Incredibly Long Library Series Title That Should Never Compete With Search"
    var query = "volume"
    let panel = LibrarySearchPanelState(
      query: query, source: .LOCAL, sourceItems: [], results: [],
      contextTitle: title, isSeriesBrowseActive: true, onQueryChanged: { query = $0 })
    #expect(panel.searching && panel.controller.isOpen)
    #expect(panel.model.placeholder == "Title or number")
    panel.setQuery("")
    #expect(query.isEmpty)
    panel.leave(.Cancel)
    panel.finishClosing()
    #expect(!panel.controller.isOpen && query == "volume")
  }
}

@MainActor @Suite struct UnifiedReaderAppFlowTest {
  @Test func librarySearchFiltersCyrillicCatalogItemsFromToolbar() async throws {
    try await withFrame { frame, _ in
      let items = ["Некрополи Петербурга", "Remote Book"].map {
        ReadableItem(id: $0, sourceType: .KAVITA, libraryId: "k-comics", title: $0, format: .EPUB)
      }
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("петербурга")
      var ui = frame.graph.owner.uiState
      ui.items = items
      frame.updateSearch(ui)
      try await eventually { panel.shown.map(\.title) == ["Некрополи Петербурга"] }
    }
  }

  @Test func libraryErrorMessagesRender() async throws {
    try await withFrame { frame, directory in
      let url = directory.appendingPathComponent("bad-file.bin")
      try Data("unsupported".utf8).write(to: url)
      frame.graph.owner.onDocumentImported(url)
      try await eventually { frame.graph.toasts.current?.message.isError == true }
      #expect(frame.graph.toasts.current?.message.text == "That file isn't a book yabai can open")
      #expect(!frame.graph.owner.uiState.isReading)
    }
  }

  @Test func unreadableFileCanReopenDismissedImportSheet() async throws {
    try await withFrame { frame, directory in
      let url = directory.appendingPathComponent("bad-file.bin")
      try Data("unsupported".utf8).write(to: url)
      let presentation = LibraryImportPresentation()
      presentation.start(url, owner: frame.graph.owner, files: frame.files)
      #expect(presentation.fileName == "bad-file.bin" && presentation.inFlight)
      presentation.presented = false
      try await eventually { !presentation.inFlight }
      #expect(presentation.presented && presentation.unreadable)
      #expect(!frame.graph.owner.uiState.isReading)
      #expect(frame.graph.toasts.current == nil)
    }
  }

  @Test func downloadsBrowseKeepsAReaderOpenedDuringDismissal() async throws {
    try await withFrame { frame, directory in
      let book = try await importBook(frame, directory)
      let owner = frame.graph.owner
      frame.update(owner.uiState)
      frame.library.browseFromDownloads(frame.library.key)
      #expect(owner.uiState.isReading && owner.uiState.selectedItem == book)
    }
  }

  @Test func importOpensReaderAndReopensOnLastPage() async throws {
    try await withFrame { frame, directory in
      let owner = frame.graph.owner
      let book = try await importBook(frame, directory)
      let session = frame.graph.stores.comicSession
      session.saveSpreadMode(item: book, spreadMode: .Single)
      session.savePage(item: book, pageIndex: 1, pageCount: 3, isFinished: false)
      try await session.flushPendingWrites()
      frame.closeReader()
      try await eventually { !owner.uiState.isReading }
      frame.update(owner.uiState)
      let screen = try #require(frame.library.home)
      screen.callbacks.onItemSelected(book)
      try await eventually { owner.uiState.isReading }
      #expect(session.loadPage(item: book) == 1)
    }
  }

  @Test func importedItemCanBeRemovedFromOverflowMenu() async throws {
    try await withFrame { frame, directory in
      let owner = frame.graph.owner
      let book = try await importBook(frame, directory)
      try await owner.onBackPressed()
      frame.update(owner.uiState)
      let page = frame.library.book
      page.open(book)
      frame.library.configure(page)
      try #require(page.item?.id == book.id)
      try #require(frame.graph.stores.documents.getImportedItems().contains { $0.id == book.id })
      page.confirmRemove = true
      page.removeImported()
      #expect(!page.isPresented)
      // Progress and metadata can change while leaving the reader. Track the import by ID.
      try await eventually {
        !owner.uiState.items.contains { $0.id == book.id }
          && frame.graph.stores.documents.getImportedItems().isEmpty
      }
      #expect(!page.isPresented && frame.graph.stores.documents.getImportedItems().isEmpty)
    }
  }

  func importBook(_ frame: PhoneFrame, _ directory: URL) async throws -> ReadableItem {
    // A ZIP containing three small PNGs. Exercise the real picker callback, copy and session store.
    let bytes = try #require(
      Data(
        base64Encoded: """
          UEsDBBQAAAAAAAAAIQB6JwhBRgAAAEYAAAAFAAAAMC5wbmeJUE5HDQoaCgAAAA1JSERSAAAAAQAAAAEIBgAAAB8V
          xIkAAAANSURBVHicY2BocPgPAAMEAcCp61pDAAAAAElFTkSuQmCCUEsDBBQAAAAAAAAAIQBOEO0kRgAAAEYAAAAF
          AAAAMS5wbmeJUE5HDQoaCgAAAA1JSERSAAAAAQAAAAEIBgAAAB8VxIkAAAANSURBVHicY2BscPgPAAMIAcGKGsK9
          AAAAAElFTkSuQmCCUEsDBBQAAAAAAAAAIQCtQw8NRgAAAEYAAAAFAAAAMi5wbmeJUE5HDQoaCgAAAA1JSERSAAAA
          AQAAAAEIBgAAAB8VxIkAAAANSURBVHicY2BqcPgPAAMMAcJnAEJRAAAAAElFTkSuQmCCUEsBAhQDFAAAAAAAAAAh
          AHonCEFGAAAARgAAAAUAAAAAAAAAAAAAAIABAAAAADAucG5nUEsBAhQDFAAAAAAAAAAhAE4Q7SRGAAAARgAAAAUA
          AAAAAAAAAAAAAIABaQAAADEucG5nUEsBAhQDFAAAAAAAAAAhAK1DDw1GAAAARgAAAAUAAAAAAAAAAAAAAIAB0gAA
          ADIucG5nUEsFBgAAAAADAAMAmQAAADsBAAAAAA==
          """, options: .ignoreUnknownCharacters))
    let url = directory.appendingPathComponent("Imported Akira.cbz")
    try bytes.write(to: url)
    let owner = frame.graph.owner
    owner.onDocumentImported(url)
    try await eventually { owner.uiState.isReading }
    let book = try #require(owner.uiState.selectedItem)
    #expect(book.title == "Imported Akira" && book.sourceType == .LOCAL)
    #expect(frame.graph.stores.documents.getPageCount(item: book) == 3)
    return book
  }
}
