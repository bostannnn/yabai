import AppCore
import AppKavita
import CoreCommon
import CoreDatabase
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureLists
import Foundation
import SwiftUI
import Testing

@testable import YabaiApp
@testable import YabaiUI

/// A signed-in app asks its server at once. This one doesn't answer.
private final class NoServer: URLProtocol, @unchecked Sendable {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() { client?.urlProtocol(self, didFailWithError: URLError(.cannotConnectToHost)) }
  override func stopLoading() {}
}

// Each case boots a real graph. Avoid starting more databases at once
// alongside the frame and graph lifetime suites.
@MainActor @Suite(.serialized) struct AppListsHostsTests {
  private func showLists(_ frame: PhoneFrame) async throws -> ListsScreenState {
    frame.select(.lists)
    let graph = frame.graph
    try await eventually { frame.tab == .lists && graph.lists.shelves != nil }
    try await graph.lists.refreshCatalog(graph.lists.catalogInputs(graph.owner.uiState))
    frame.update(graph.owner.uiState)
    return try #require(frame.library.lists.screen)
  }

  func own(_ frame: PhoneFrame, name: String, items: [ReadableItem] = []) async throws
    -> UserList
  {
    let graph = frame.graph
    let id = try await graph.stores.lists.createList(name: name, items: items)
    try await eventually {
      graph.lists.lists.contains { $0.id == id && $0.entries.count == items.count }
    }
    return try #require(graph.lists.lists.first { $0.id == id })
  }

  func imported(_ frame: PhoneFrame, _ directory: URL) async throws -> ReadableItem {
    let book = try await UnifiedReaderAppFlowTest().importBook(frame, directory)
    let owner = frame.graph.owner
    try await owner.onBackPressed()
    try await eventually {
      !owner.uiState.isReading && owner.uiState.items.contains { $0.id == book.id }
    }
    frame.update(owner.uiState)
    return book
  }

  @Test func deviceListOpensPushedPageAndEditorRestores() async throws {
    try await withFrame { frame, _ in
      let list = try await own(frame, name: "Voyages")
      let screen = try await showLists(frame)
      let host = frame.library.lists
      let tile = try #require(screen.catalog.visibleOf(.All).first { $0.id == list.id })
      screen.tap(tile)
      host.update()
      #expect(host.pagePushed && host.page?.list.name == "Voyages")
      host.route.modes.editList(tile)
      host.update()
      let editor = try #require(host.manual)
      editor.rename("Voyages II")
      host.update()
      #expect(host.manual === editor)
      let next = PhoneFrame(graph: frame.graph, start: SourceStartRoute(preferences: nil))
      let saved = host.sceneData
      host.state.editDraft = nil
      host.state.openListId = nil
      next.library.lists.restoreScene(saved, reader: nil)
      next.update(frame.graph.owner.uiState)
      #expect(next.library.lists.manual?.draft.name == "Voyages II")
      next.library.lists.route.bar.save()
      try await eventually {
        frame.graph.lists.lists.contains { $0.id == list.id && $0.name == "Voyages II" }
      }
      #expect(host.state.back() && !host.pagePushed)
    }
  }

  @Test func listsSearchGoesOnInTheLibraryWithTheSameWords() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      owner.onLibrarySearchQueryChanged("older")
      let match = try await own(frame, name: "Лунная ночь")
      let screen = try await showLists(frame)
      let host = frame.library.lists
      host.query("ночь лунная")
      #expect(screen.searchResult.lists.map(\.id) == [match.id] && host.state.searching)
      let search = try #require(host.searchLibrary)
      search("ночь лунная")
      let panel = try #require(frame.search)
      #expect(frame.tab == .library && panel.query == "ночь лунная")
      // The results come first here, not the keyboard. And the older search is over.
      #expect(!panel.focusRequested)
      try await eventually { owner.uiState.selectedLibrarySearchQuery.isEmpty }
      host.update()
      #expect(!host.state.searching && host.state.searchQuery.isEmpty)
      frame.cancelSearch()
      #expect(frame.tab == .library && owner.uiState.selectedLibrarySearchQuery.isEmpty)
    }
  }

  /// Started on Lists, the Library hasn't been on the screen yet, and it comes only once its shelves are worked out.
  @Test func listsSearchWaitsForALibraryThatOpensForTheFirstTime() async throws {
    let box = Sandbox()
    try await KeychainKavitaCredentialStore(storage: box.storage).save(session: KavitaStoredSession(
      displayName: "My library", baseUrl: "https://library.invalid", username: "reader",
      accessToken: "fixture", refreshToken: nil, apiKey: nil))
    SharedPreferencesAppActiveRouteStore(preferences: UserDefaultsStartupPreferences(
      suiteName: box.config.suiteName("unified_reader_active_route")
    )).save(snapshot: .init(topLevel: .Lists, selectedSource: .KAVITA))
    var config = box.config
    config.configureSession = { $0.protocolClasses = [NoServer.self] }
    let graph = try await YabaiAppGraph(configuration: config)
    defer { graph.cancel() }
    try await graph.start()
    let owner = graph.owner
    try await eventually {
      graph.stores.documents.isHydratedFlow.value && graph.stores.sessions.isHydratedFlow.value
        && owner.uiState.hydratedSources.count == SourceType.allCases.count
    }
    let frame = PhoneFrame(graph: graph, start: SourceStartRoute(preferences: nil))
    _ = try await own(frame, name: "First")
    _ = try await showLists(frame)
    let host = frame.library.lists
    #expect(owner.uiState.selectedSource == .KAVITA)

    // On the way there, another tab gives the words up.
    host.query("harbour")
    let search = try #require(host.searchLibrary)
    search("harbour")
    #expect(frame.tab == .lists && frame.search == nil && frame.wordsForLibrary != nil)
    frame.select(.lists)
    #expect(frame.wordsForLibrary == nil)

    search("harbour")
    #expect(frame.tab == .lists && frame.search == nil)
    frame.update(owner.uiState)
    #expect(frame.wordsForLibrary != nil)
    try await eventually { frame.tab == .library }
    frame.update(owner.uiState)
    let panel = try #require(frame.search)
    #expect(panel.query == "harbour" && panel.source == .KAVITA && frame.wordsForLibrary == nil)
    // Once: the next change of the state doesn't open it again.
    frame.cancelSearch()
    frame.update(owner.uiState)
    #expect(frame.search == nil)
    try await stop(graph)
  }

  @Test func listCoverRemovalRequiresConfirmation() async throws {
    try await withFrame { frame, directory in
      let graph = frame.graph
      let book = try await imported(frame, directory)
      let list = try await own(frame, name: "First", items: [book])
      let screen = try await showLists(frame)
      screen.tap(list)
      frame.library.lists.update()
      let page = try #require(frame.library.lists.page)
      let row = try #require(page.shown.first)
      var requests: [String] = []
      let menu = page.bookMenu(row.book, context: frame.library.itemActions()) { item in
        requests.append(item.id)
        graph.owner.onDeleteImportedItem(item)
      }
      let remove = try #require(menu.first { $0.title == "Remove from library" })
      let documents = graph.stores.documents
      #expect(documents.getPageCount(item: book) == 3)
      remove.action()
      #expect(page.deleteImportedItem?.id == book.id)
      page.dismissImportedRemoval()
      #expect(page.deleteImportedItem == nil && requests.isEmpty)
      #expect(documents.getPageCount(item: book) == 3)
      #expect(graph.owner.uiState.items.contains { $0.id == book.id })
      remove.action()
      page.confirmImportedRemoval(try #require(page.deleteImportedItem))
      #expect(page.deleteImportedItem == nil && requests == [book.id])
      try await eventually {
        documents.getPageCount(item: book) == 0
          && !graph.owner.uiState.items.contains { $0.id == book.id }
      }
    }
  }

  @Test func searchCannotReplaceAnActiveEditor() async throws {
    try await withFrame { frame, _ in
      let first = try await own(frame, name: "First")
      let second = try await own(frame, name: "Second")
      let screen = try await showLists(frame)
      let host = frame.library.lists
      host.query("First")
      let match = try #require(screen.searchResult.lists.first)
      try #require(screen.menu(match).first { $0.id == "edit" }).action()
      host.update()
      let editor = try #require(host.manual)
      editor.rename("Draft")
      // A late tap on a result must leave the draft alone.
      screen.tap(match)
      host.update()
      #expect(host.manual === editor && host.state.editDraft?.name == "Draft")
      screen.actions.onEdit(second)
      host.update()
      #expect(host.page?.list.id == first.id && host.manual === editor)
      #expect(host.state.editDraft?.name == "Draft")
      host.open(first.id)
      host.update()
      #expect(host.manual === editor && host.state.editDraft?.name == "Draft")
    }
  }

  @Test func searchSelectionBelongsToTheVisibleOverview() async throws {
    try await withFrame { frame, _ in
      let first = try await own(frame, name: "First")
      let second = try await own(frame, name: "Second")
      let screen = try await showLists(frame)
      let host = frame.library.lists
      let stale = try #require(screen.menu(second).first { $0.id == "select" })
      screen.tap(first)
      host.update()
      host.query("Second")
      let result = try #require(screen.searchResult.lists.first)
      let covered = screen.menu(result).first { $0.id == "select" }
      #expect(covered == nil)
      stale.action()
      #expect(host.state.selection == nil && host.page?.list.id == first.id)
      #expect(host.state.back() && !host.pagePushed)
      host.update()
      let match = try #require(screen.searchResult.lists.first)
      try #require(screen.menu(match).first { $0.id == "select" }).action()
      host.update()
      #expect(frame.tab == .lists && host.state.selection == [second.id])
      guard case .selectingLists = host.route.bar.mode else {
        Issue.record("The overview selection bar is covered")
        return
      }
      #expect(host.state.back() && host.state.selection == nil)
    }
  }

  @Test func clearingFiltersWhileAddingPersistsOnlyTheClear() async throws {
    try await withFrame { frame, directory in
      _ = try await imported(frame, directory)
      let owner = frame.graph.owner
      let prefs = frame.graph.stores.preferences.browse.preferencesFlow
      let pdf = LibraryFilterState(formats: [.PDF])
      owner.openLibrarySource(.LOCAL)
      owner.onLibraryFiltersChanged(pdf)
      try await eventually { prefs.value.filtersBySource[.LOCAL] == pdf }
      let list = try await own(frame, name: "First")
      _ = try await showLists(frame)
      frame.library.lists.route.modes.addBooks(list)
      frame.update(owner.uiState)
      let screen = try #require(frame.library.home)
      #expect(screen.input.addingToList == list.name && screen.input.filters == pdf)
      screen.callbacks.onFilterStateChanged(.init(formats: [.EPUB]))
      // Wait for the next write on the same queue before reading the saved filters.
      owner.onLibrarySortModeChanged(.PAGES)
      try await eventually { prefs.value.sortsBySource[.LOCAL] == .PAGES }
      #expect(owner.uiState.selectedLibraryFilters.formats == [.EPUB])
      #expect(prefs.value.filtersBySource[.LOCAL] == pdf)
      screen.callbacks.onClearFilters()
      frame.library.cancelAdding(screen)
      #expect(owner.uiState.selectedLibraryFilters.isEmpty)
      try await eventually { prefs.value.filtersBySource[.LOCAL]?.isEmpty != false }
    }
  }

  @Test func newSmartListStartsAtOverviewAfterPagesChip() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      owner.openLibrarySource(.LOCAL)
      let range = LibraryFilterState(pages: .init(min: 1, max: 10))
      owner.onLibraryFiltersChanged(range, persist: false)
      try await eventually { owner.uiState.selectedLibraryFilters == range }
      frame.update(owner.uiState)
      let screen = try #require(frame.library.home)
      @MainActor func sheet() -> LibraryFilterSheetState {
        LibraryFilterSheetState(
          panels: screen.input.filterPanels, filters: screen.input.filters, shownCount: 0,
          initialPanel: screen.saved.openFilterPanel.flatMap(LibraryFilterPanel.init(rawValue:)),
          listMode: screen.input.filterListMode)
      }
      screen.tapAppliedFilter(at: 0)
      frame.update(owner.uiState)
      #expect(screen.saved.isFilterSheetOpen && sheet().page == .Pages)
      screen.dismissFilters()
      _ = try await showLists(frame)
      frame.library.lists.route.modes.pickSmartSource(.LOCAL)
      frame.update(owner.uiState)
      #expect(frame.library.home === screen && screen.saved.isFilterSheetOpen)
      let smart = sheet()
      #expect(smart.page == nil && smart.title == "New smart list")
    }
  }

  #if os(macOS)
    @Test func listsOverviewCoverLiesInItsFolder() async throws {
      try await withFrame { frame, directory in
        let book = try await imported(frame, directory)
        let graph = frame.graph
        try await eventually { graph.lists.lists.contains { $0.kind == .WantToRead } }
        let want = try #require(graph.lists.lists.first { $0.kind == .WantToRead })
        try await graph.stores.lists.addItems(listId: want.id, items: [book])
        try await eventually { graph.lists.lists.contains { $0.id == want.id && $0.contains(book.id) } }
        let screen = try await showLists(frame)
        let overview = try await coverFrame { cover in
          ListsScreen(state: screen, contentTopInset: .zero, cover: cover)
        }
        let fan = AppListFolderDefaults.phone().cover(0, width: 393 - 2 * appGutter())
        #expect(abs(overview.minX - appGutter() - fan.minX) < 1 && abs(overview.width - fan.width) < 1)

        frame.library.lists.query(want.name)
        let result = try await coverFrame { cover in
          ListsScreen(state: screen, contentTopInset: .zero, cover: cover)
        }
        #expect(abs(result.minX - appGutter()) < 1)
      }
    }

    private func coverFrame<Content: View>(_ content: (@escaping ListCover) -> Content) async throws
      -> CGRect
    {
      var face: CGRect?
      let root = content { _ in
        AnyView(Color.clear.onGeometryChange(for: CGRect.self) {
          $0.frame(in: .named("phone"))
        } action: { face = $0 })
      }
      let view = NSHostingView(
        rootView: root.coordinateSpace(name: "phone").frame(width: 393, height: 700))
      view.frame = CGRect(x: 0, y: 0, width: 393, height: 700)
      try await eventually {
        view.layoutSubtreeIfNeeded()
        return face != nil
      }
      return try #require(face)
    }
  #endif

  @Test func bookPageAddMembershipRemoveAndUndo() async throws {
    try await withFrame { frame, directory in
      let graph = frame.graph
      let book = try await imported(frame, directory)
      let host = frame.library.lists
      host.route.create("Trip", nil)
      try await eventually { graph.lists.lists.contains { $0.name == "Trip" } }
      let list = try #require(graph.lists.lists.first { $0.name == "Trip" })
      frame.library.requestBook(book.id, source: .LOCAL)
      let page = frame.library.book
      page.perform(.addToList)
      try await eventually { host.add != nil }
      let add = try #require(host.add)
      #expect(add.book === page && page.isPresented)
      add.host.isNewListOpen = true
      let scene = LibraryScene(frame.library)
      let reopened = PhoneFrame(graph: graph, start: SourceStartRoute(preferences: nil))
      scene.restore(reopened.library)
      #expect(reopened.library.lists.add?.host.isNewListOpen == true)
      #expect(reopened.library.lists.add?.book === reopened.library.book)
      add.host.isNewListOpen = false
      let row = try #require(
        add.host.sheet.sections.flatMap(\.rows).first { $0.list.id == list.id })
      add.host.sheet.toggle(row, onSetInList: add.host.setInList)
      try await eventually {
        graph.lists.lists.contains { $0.id == list.id && $0.contains(book.id) }
      }
      host.add = nil
      try await graph.lists.refreshCatalog(graph.lists.catalogInputs(graph.owner.uiState))
      #expect(page.actionContext.listsContaining(book).contains { $0.listId == list.id })
      page.openList(list.id)
      try await eventually { frame.tab == .lists && !page.isPresented }
      frame.update(graph.owner.uiState)
      let opened = try #require(host.page)
      opened.selectAll()
      host.route.bar.changeBooks(
        try #require(opened.selection), remove: true)
      try await eventually { graph.lists.lists.contains { $0.id == list.id && $0.entries.isEmpty } }
      let toast = try #require(graph.toasts.current)
      #expect(toast.message.text == "1 book removed" && toast.message.actionLabel == "Undo")
      graph.toasts.performAction(toast)
      try await eventually {
        graph.lists.lists.contains { $0.id == list.id && $0.contains(book.id) }
      }
    }
  }

  @Test func libraryFiltersSavePicksAndOfferOpen() async throws {
    try await withFrame { frame, _ in
      let graph = frame.graph
      let host = frame.library.lists
      let filters = LibraryFilterState(formats: [.CBZ], genres: ["Drama"])
      let library = try #require(frame.library.home)
      let save = try #require(library.callbacks.onSaveFiltersAsList)
      save(filters)
      let source = graph.owner.uiState.selectedSource
      host.createSmart("Comics", nil)
      try await eventually {
        graph.lists.lists.contains { $0.name == "Comics" } && graph.toasts.current != nil
      }
      let list = try #require(graph.lists.lists.first { $0.name == "Comics" })
      #expect(list.smart?.filter?.filters == filters && list.smart?.filter?.sourceType == source)
      let toast = try #require(graph.toasts.current)
      #expect(toast.message.text == "Saved to Lists" && toast.message.actionLabel == "Open")
      graph.toasts.performAction(toast)
      try await eventually { frame.tab == .lists && host.state.openListId == list.id }
    }
  }

  @Test func leavingBookSavesContextForFirstReaderOfRestoredScene() async throws {
    try await withFrame { frame, directory in
      let book = try await imported(frame, directory)
      let list = try await own(frame, name: "Order", items: [book])
      let owner = frame.graph.owner
      let host = frame.library.lists
      let screen = try await showLists(frame)
      screen.tap(list)
      host.update()
      let page = try #require(host.page)
      page.tap(try #require(page.books.first))
      try await eventually {
        owner.uiState.isReading && owner.uiState.readerListContext?.listId == list.id
      }
      host.updateReader(owner.uiState)
      try await owner.onBackPressed()
      try await eventually { !owner.uiState.isReading }
      host.updateReader(owner.uiState)
      let restored = PhoneFrame(graph: frame.graph, start: SourceStartRoute(preferences: nil))
      restored.library.lists.restoreScene(nil, reader: host.readerData)
      owner.onItemSelected(book)
      try await eventually { owner.uiState.isReading }
      #expect(owner.uiState.readerListContext == nil)
      restored.library.lists.updateReader(owner.uiState)
      #expect(
        owner.uiState.readerListContext
          == .init(listId: list.id, title: "Order", itemIds: [book.id]))
    }
  }

  @Test func keepDownloadedQueuesNextThreeRemoteBooks() async throws {
    try await withFrame { frame, _ in
      let graph = frame.graph
      let books = (1...4).map { number in
        ReadableItem(
          id: "grimmory:item:\(number)", sourceType: .GRIMMORY, libraryId: "lib",
          remoteId: String(number), title: "Book \(number)", format: .EPUB)
      }
      let list = try await own(frame, name: "Weekend", items: books)
      graph.lists.setKeepNextDownloaded(list, keep: true)
      try await eventually {
        graph.lists.lists.contains { $0.id == list.id && $0.keepNextDownloaded }
      }
      var ui = graph.owner.uiState
      ui.items = books
      frame.library.lists.updateReader(ui)
      try await eventually { !graph.owner.downloadsSnapshot.entries.isEmpty }
      let entries = try await graph.stores.downloads.getEntries()
      #expect(entries.flatMap(\.actionItems).map(\.id) == books.prefix(3).map(\.id))
      frame.library.lists.downloads.stop()
    }
  }

  @Test func cblPickerCreatesReadingOrderWithMissingIssue() async throws {
    try await withFrame { frame, directory in
      let graph = frame.graph
      let host = frame.library.lists
      _ = try await showLists(frame)
      host.route.bar.requestImport()
      host.update()
      #expect(host.picker.isPresented && !host.state.isImportRequested)
      let issue = ReadableItem(
        id: "issue-one", sourceType: .KAVITA, libraryId: "lib",
        remoteId: "1", title: "Salt #1", format: .CBZ, kind: .COMIC,
        comicMetadata: .init(series: "Salt", issueNumber: "1"))
      try await graph.stores.remoteCatalog.replaceSourceCatalog(
        sourceType: .KAVITA,
        libraries: [
          .init(
            id: "lib", sourceType: SourceType.KAVITA.rawValue, title: "Comics",
            remoteId: "1", contentType: "COMICS")
        ], items: [issue.toEntity(updatedAtEpochMillis: 1)], syncGroups: [])
      try await eventually { graph.owner.uiState.items.contains { $0.id == issue.id } }
      let file = directory.appendingPathComponent("Salt.cbl")
      let fixture = """
        <ReadingList><Name>Winter</Name><Books>
        <Book Series="Salt" Number="2"/><Book Series="Salt" Number="1"/>
        </Books></ReadingList>
        """
      try Data(fixture.utf8).write(to: file)
      try await host.importOrder(file)
      try await eventually {
        graph.lists.lists.contains { $0.name == "Winter" && $0.entries.count == 2 }
      }
      _ = try await showLists(frame)
      let page = try #require(host.page)
      #expect(page.list.isReadingOrder && page.books.map(\.isMissing) == [true, false])
      #expect(page.books.map(\.entry.itemId) == ["cbl:salt#2", issue.id])
      #expect(
        graph.toasts.current?.message.text == "Imported 1 of 2 issues; 1 isn't in your library")
    }
  }

  @Test func selectionAddsToNewListAndAddingModeSeedsOnlyOnce() async throws {
    try await withFrame { frame, directory in
      let book = try await imported(frame, directory)
      let graph = frame.graph
      let route = frame.library
      let host = route.lists
      let other = book.copy {
        $0.id = "second"
        $0.title = "Other"
      }
      var ui = graph.owner.uiState
      ui.visibleItems = [book, other]
      ui.remoteDownloadActionAvailability = .init(downloadableItemIds: [book.id])
      route.update(ui)
      let screen = try #require(route.home)
      screen.startSelection(item: book)
      screen.performSelection(.addToList)
      let add = try #require(host.add)
      #expect(!screen.selectionMode && add.book == nil && add.items.map(\.id) == [book.id])
      add.host.create("Two", nil)
      host.add = nil
      try await eventually {
        graph.lists.lists.contains { $0.name == "Two" && $0.contains(book.id) }
      }
      let list = try #require(graph.lists.lists.first { $0.name == "Two" })
      host.route.modes.addBooks(list)
      route.update(ui)
      #expect(screen.selectionMode && screen.selectedIds == [book.id])
      screen.toggle(book)
      screen.toggle(other)
      route.update(ui)
      #expect(screen.selectedIds == [other.id])
      route.doneAddingBooks(screen)
      try await eventually {
        graph.lists.lists.contains { $0.id == list.id && $0.entries.map(\.itemId) == [other.id] }
      }
      #expect(frame.tab == .lists && !screen.selectionMode && host.state.openListId == list.id)
    }
  }

  @Test func newSmartOpensFiltersThenRestoresLibraryAndChangeFiltersDiscards() async throws {
    try await withFrame { frame, _ in
      let graph = frame.graph
      let owner = graph.owner
      let host = frame.library.lists
      owner.openLibrarySource(.LOCAL)
      let before = LibraryFilterState(formats: [.PDF])
      owner.onLibraryFiltersChanged(before, persist: false)
      try await eventually { owner.uiState.selectedLibraryFilters == before }
      _ = try await showLists(frame)
      host.route.modes.pickSmartSource(.LOCAL)
      frame.update(owner.uiState)
      let screen = try #require(frame.library.home)
      #expect(screen.saved.isFilterSheetOpen && screen.input.filters.isEmpty)
      let filters = LibraryFilterState(formats: [.CBZ])
      screen.callbacks.onFilterStateChanged(filters)
      frame.update(owner.uiState)
      let mode = try #require(screen.input.filterListMode)
      #expect(mode.primaryEnabled && mode.title == "New smart list")
      mode.onPrimary()
      #expect(host.save?.inFilters == true)
      host.createSmart("Comics", nil)
      try await eventually {
        frame.tab == .lists && graph.lists.lists.contains { $0.name == "Comics" }
      }
      let list = try #require(graph.lists.lists.first { $0.name == "Comics" })
      #expect(owner.uiState.selectedLibraryFilters == before && host.state.openListId == list.id)
      _ = try await showLists(frame)
      let page = try #require(host.page)
      page.openFilters()
      frame.update(owner.uiState)
      let change = try #require(frame.library.home?.input.filterListMode)
      #expect(change.title == list.name && owner.uiState.selectedLibraryFilters == filters)
      change.onCancel()
      #expect(frame.tab == .lists && owner.uiState.selectedLibraryFilters == before)
    }
  }

  @Test func selectionPinUndoPreservesAnExistingPin() async throws {
    try await withFrame { frame, _ in
      let graph = frame.graph
      let first = try await own(frame, name: "One")
      let second = try await own(frame, name: "Two")
      graph.lists.setPinned([first.id], pinned: true)
      try await eventually { graph.lists.preferences[first.id]?.isPinned == true }
      let screen = try await showLists(frame)
      screen.select([first.id, second.id])
      screen.pinSelection()
      try await eventually { graph.lists.preferences[second.id]?.isPinned == true }
      let toast = try #require(graph.toasts.current)
      #expect(screen.route.selection == nil && toast.message.text == "1 list pinned")
      graph.toasts.performAction(toast)
      try await eventually { graph.lists.preferences[second.id]?.isPinned != true }
      #expect(graph.lists.preferences[first.id]?.isPinned == true)
    }
  }

  @Test func ruleOnlySmartListKeepsItsEditorAcrossUpdates() async throws {
    try await withFrame { frame, _ in
      let graph = frame.graph
      let host = frame.library.lists
      let spec = smartSpecFromFilters(.init(formats: [.CBZ]), graph.owner.uiState)
      let id = try await graph.stores.lists.createSmartList(
        name: "Old", spec: .init(rules: spec.rules))
      try await eventually { graph.lists.lists.contains { $0.id == id } }
      let screen = try await showLists(frame)
      let list = try #require(screen.catalog.own.first { $0.id == id })
      screen.actions.onEdit(list)
      host.update()
      let editor = try #require(host.smart)
      try editor.change { $0.name = "Renamed" }
      host.update()
      #expect(host.smart === editor && host.state.libraryMode == nil)
      host.route.bar.save()
      try await eventually { graph.lists.lists.contains { $0.id == id && $0.name == "Renamed" } }
    }
  }

  @Test func localNarrowingDoesNotChangeTheLibrary() async throws {
    try await withFrame { frame, directory in
      let book = try await imported(frame, directory)
      let list = try await own(frame, name: "One", items: [book])
      let screen = try await showLists(frame)
      let host = frame.library.lists
      screen.tap(list)
      host.update()
      let page = try #require(host.page)
      let before = frame.graph.owner.uiState.selectedLibraryFilters
      page.openFilters()
      let filters = try #require(host.filters)
      filters.apply(.init(formats: [.PDF]))
      #expect(page.shown.isEmpty && filters.shownCount == 0 && filters.totalCount == 1)
      filters.clearAll()
      #expect(page.shown.count == 1 && frame.graph.owner.uiState.selectedLibraryFilters == before)
      filters.dismiss()
      #expect(host.filters == nil)
    }
  }

  @Test func homeOrderFollowsFinishedBookAndOpensItsList() async throws {
    try await withFrame { frame, _ in
      let a = ReadableItem(
        id: "a", sourceType: .LOCAL, libraryId: "local", title: "First", format: .CBZ)
      let b = a.copy {
        $0.id = "b"
        $0.title = "Second"
      }
      let list = try await own(frame, name: "Duo", items: [a, b])
      frame.graph.lists.markOpened(list.id)
      try await eventually {
        frame.graph.lists.lists.contains { $0.id == list.id && $0.lastOpenedAtEpochMillis > 0 }
      }
      var ui = frame.graph.owner.uiState
      ui.selectedSource = .LOCAL
      ui.items = [a, b]
      ui.sourceItems = [a, b]
      ui.progressByItemId = [
        a.id: .init(label: "Finished", fraction: 1, lastReadAtEpochMillis: 1, isFinished: true)
      ]
      frame.library.update(ui)
      try await frame.library.refreshHomeOrder(ui)
      let card = try #require(frame.library.piles.current?.front?.order)
      #expect(card.item.id == b.id && card.readLabel == "Read")
      card.onOpenList()
      try await eventually {
        frame.tab == .lists && frame.library.lists.state.openListId == list.id
      }
    }
  }

  #if os(macOS)
    @Test func mountedEffectsTrackTheStoreWithoutAnotherAppStateUpdate() async throws {
      try await withFrame { frame, _ in
        frame.start.finish()
        _ = try await showLists(frame)
        // Layout alone does not guarantee that SwiftUI has started the catalog task.
        var appeared = false
        let view = NSHostingView(rootView: Color.clear.modifier(AppListEffects(frame: frame))
          .onAppear { appeared = true })
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 393, height: 700),
          styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = view
        defer { window.orderOut(nil); window.contentView = nil }
        window.orderFront(nil)
        try await eventually { appeared }
        let list = try await own(frame, name: "New arrival")
        let host = frame.library.lists
        try await eventually {
          view.layoutSubtreeIfNeeded()
          return host.screen?.catalog.own.contains { $0.id == list.id } == true
        }
        host.screen?.tap(list)
        try await eventually {
          view.layoutSubtreeIfNeeded()
          return host.page?.list.id == list.id
        }
        host.route.bar.whatShows()
        try await eventually {
          view.layoutSubtreeIfNeeded()
          return host.showing != nil
        }
      }
    }
  #endif

  @Test func finishedRecordsOrderAndShowsItOverFinished() async throws {
    try await withFrame { frame, directory in
      let graph = frame.graph
      let host = frame.library.lists
      let book = try await imported(frame, directory)
      let list = try await own(frame, name: "One volume", items: [book])
      try await eventually { graph.lists.finishedLists != nil }
      graph.lists.openBookFromList(
        list, item: book, onListItemSelected: graph.owner.onListItemSelected)
      try await eventually { graph.owner.uiState.isReading }
      graph.owner.onReaderCompletionRequested()
      try await eventually { graph.owner.uiState.readerCompletionState != nil }
      let ui = graph.owner.uiState
      frame.update(ui)
      host.updateReader(ui)
      #expect(frame.finished.current(book.id) != nil)
      let dialog = try #require(host.finished)
      #expect(dialog.shown?.name == list.name && dialog.shown?.bookCount == 1)
      dialog.done()
      try await eventually { graph.lists.finishedLists?.first?.listId == list.id }
      host.updateFinished(ui)
      #expect(dialog.shown == nil)
      #expect(graph.lists.journalFinishedLists(ui).first?.books.map(\.id) == [book.id])
    }
  }
}
