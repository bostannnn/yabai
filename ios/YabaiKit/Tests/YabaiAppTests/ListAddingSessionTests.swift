import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import Testing

@testable import YabaiApp

extension AppListsHostsTests {
  @Test func devicePicksAcrossSourcesKeepPickOrder() async throws {
    try await withFrame { frame, _ in
      let local = ReadableItem(id: "local", sourceType: .LOCAL, libraryId: "local", isLocalImport: true,
                               title: "Home", format: .EPUB)
      let owner = frame.graph.owner
      owner.openLibrarySource(.LOCAL)
      let route = frame.library
      let list = try await own(frame, name: "Travel")
      route.lists.route.modes.addBooks(list)
      var initial = owner.uiState
      initial.visibleItems = [local]
      route.update(initial)
      let home = try #require(route.home)
      home.tap(local)
      #expect(route.lists.adding.count == 1)
      var switched = owner.uiState
      switched.selectedSource = .GRIMMORY
      let remote = ReadableItem(id: "remote", sourceType: .GRIMMORY, libraryId: "lib", title: "Away", format: .EPUB)
      switched.visibleItems = [remote]
      route.update(switched)
      let next = try #require(route.home)
      #expect(next.selectionMode && next.selectedIds.isEmpty && !next.hideTabBar)
      #expect(!route.lists.adding.askingToSave)
      next.tap(remote)
      #expect(route.lists.adding.count == 2)
      route.doneAddingBooks(next)
      try await eventually {
        frame.graph.lists.lists.contains { $0.id == list.id && $0.entries.map(\.itemId) == [local.id, remote.id] }
      }
    }
  }

  @Test func serverExitAsksOnlyWithNetChanges() async throws {
    try await withFrame { frame, _ in
      let route = frame.library
      let host = route.lists
      var list = try await own(frame, name: "Remote")
      list.server = .init(sourceType: .GRIMMORY, remoteId: "1", isOwned: true)
      let book = ReadableItem(id: "a", sourceType: .GRIMMORY, libraryId: "lib", title: "Away", format: .EPUB)
      for changed in [false, true] {
        host.route.modes.addBooks(list)
        var ui = frame.graph.owner.uiState
        ui.visibleItems = [book]
        route.update(ui)
        let screen = try #require(route.home)
        screen.tap(book)
        if !changed { screen.tap(book) }
        ui.selectedSource = .LOCAL
        route.update(ui)
        #expect(host.adding.askingToSave == changed)
        if changed {
          #expect(host.adding.question == "Save changes to Remote?")
          #expect(host.adding.summary == "1 book added")
          host.adding.resolve(host, save: false)
        }
        #expect(host.state.libraryMode == nil)
      }
    }
  }

  @Test func twoSearchPicksAndImmediateStopAdding() async throws {
    try await withFrame { frame, _ in
      let owner = frame.graph.owner
      owner.openLibrarySource(.LOCAL)
      let route = frame.library
      let host = route.lists
      let list = try await own(frame, name: "Travel")
      host.route.modes.addBooks(list)
      var ui = owner.uiState
      ui.items = ["Salt", "Salt Lake"].map {
        ReadableItem(id: $0, sourceType: .LOCAL, libraryId: "local", isLocalImport: true, title: $0, format: .EPUB)
      }
      ui.visibleItems = ui.items
      route.update(ui)
      let screen = try #require(route.home)
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("Salt")
      frame.updateSearch(ui)
      try await eventually { panel.shown.count == 2 }
      let second = try #require(panel.shown.last)
      panel.submit()
      panel.leave(.Open(second))
      #expect(frame.search === panel && !panel.isClosing && !panel.sections.contains(.showAll))
      #expect(host.adding.count == 2 && panel.shown.allSatisfy { panel.picks?.contains($0.id) == true })
      frame.cancelSearch()
      route.cancelAdding(screen)
      #expect(!host.adding.askingToSave && host.state.libraryMode == nil)
      #expect(owner.uiState.topLevel == .Lists)
      host.route.modes.addBooks(list)
      route.update(ui)
      #expect(host.adding.count == 0 && screen.selectedIds.isEmpty)
      #expect(frame.graph.lists.lists.first { $0.id == list.id }?.entries.isEmpty == true)
    }
  }

  @Test func leavingTabSavesSearchPickAndRemoval() async throws {
    try await withFrame { frame, _ in
      let local = ReadableItem(id: "local", sourceType: .LOCAL, libraryId: "local", isLocalImport: true,
                               title: "Home", format: .EPUB)
      let owner = frame.graph.owner
      owner.openLibrarySource(.LOCAL)
      let list = try await own(frame, name: "Travel", items: [local])
      let route = frame.library
      let host = route.lists
      host.route.modes.addBooks(list)
      var initial = owner.uiState
      initial.items = [local]
      initial.visibleItems = [local]
      route.update(initial)
      frame.select(.search)
      let panel = try #require(frame.search)
      panel.setQuery("Home")
      frame.updateSearch(initial)
      try await eventually { panel.shown.map(\.id) == [local.id] }
      #expect(panel.picks?.contains(local.id) == true)
      #expect(!panel.sections.contains(.showAll))
      panel.submit()
      #expect(panel.picks?.contains(local.id) == false && !panel.isClosing)
      #expect(!owner.uiState.isReading && host.adding.count == 0)
      #expect(host.adding.summary == "1 book removed")
      let other = local.copy { $0.id = "second" }
      initial.items = [local, other]
      frame.updateSearch(initial)
      try await eventually { panel.shown.count == 2 }
      panel.leave(.Open(other))
      #expect(frame.search === panel && !panel.isClosing && panel.picks?.contains(other.id) == true)
      frame.select(.settings)
      route.update(owner.uiState)
      #expect(host.adding.askingToSave)
      #expect(host.adding.summary == "1 book added, 1 removed")
      host.adding.resolve(host, save: true)
      #expect(frame.tab == .settings && host.state.libraryMode == nil)
      try await eventually {
        frame.graph.lists.lists.contains { $0.id == list.id && $0.entries.map(\.itemId) == [other.id] }
      }
    }
  }

  @Test func untouchedListSurvivesSortAndFilterRoundTrips() async throws {
    try await withFrame { frame, directory in
      let book = try await imported(frame, directory)
      let owner = frame.graph.owner
      owner.openLibrarySource(.LOCAL)
      let list = try await own(frame, name: "Original", items: [book])
      let route = frame.library
      route.lists.route.modes.addBooks(list)
      let initial = owner.uiState
      route.update(initial)
      let screen = try #require(route.home)
      try #require(screen.selectedIds == [book.id])

      var sorted = initial
      sorted.librarySortsBySource[.LOCAL] = initial.selectedLibrarySortMode == .TITLE ? .LAST_READ : .TITLE
      sorted.libraryBrowseContextKey = "local:root|sort=" + sorted.selectedLibrarySortMode.rawValue
      var filtered = initial
      filtered.libraryFiltersBySource[.LOCAL] = .init(formats: [.EPUB])
      filtered.libraryBrowseContextKey = "local:root|formats=EPUB"
      filtered.visibleItems = []
      for other in [sorted, filtered] {
        route.update(other)
        route.update(initial)
        #expect(screen.selectedIds == [book.id])
        let shown = screen.allSelectableItems
        let ids = ModelStringSet(screen.selectedIds)
        let change = try addingChange(
          picked: shown.filter { ids.contains($0.id) }, shown: shown, inList: [book.id],
          catalog: initial.items)
        #expect(change.removed.isEmpty && change.added.isEmpty)
        #expect(route.lists.adding.changes.shown.isEmpty)
      }
      route.doneAddingBooks(screen)
      #expect(route.lists.state.openListId == list.id && !screen.selectionMode)
    }
  }

  @Test func explicitChangesSurviveFilteringAndDoneWhileHidden() async throws {
    try await withFrame { frame, directory in
      let original = try await imported(frame, directory)
      frame.graph.owner.openLibrarySource(.LOCAL)
      let added = original.copy { $0.id = "added" }
      let other = original.copy { $0.id = "other" }
      let route = frame.library
      let list = try await own(frame, name: "Edit", items: [original])
      route.lists.route.modes.addBooks(list)
      var all = frame.graph.owner.uiState
      all.visibleItems = [original, added, other]
      route.update(all)
      let screen = try #require(route.home)
      screen.tap(original)
      screen.tap(added)
      var filtered = all
      filtered.libraryBrowseContextKey = "local:root|filtered"
      filtered.visibleItems = [other]
      route.update(filtered)
      #expect(screen.selectedIds.isEmpty)
      route.update(all)
      #expect(screen.selectedIds == [added.id])
      route.update(filtered)
      route.doneAddingBooks(screen)
      try await eventually {
        frame.graph.lists.lists.contains { $0.id == list.id && $0.entries.map(\.itemId) == [added.id] }
      }
    }
  }

  @Test func latePageSeedsMembershipAndDoesNotUndoExplicitChanges() async throws {
    try await withFrame { frame, directory in
      let first = try await imported(frame, directory)
      frame.graph.owner.openLibrarySource(.LOCAL)
      let late = first.copy { $0.id = "late" }
      let extra = first.copy { $0.id = "extra" }
      let list = try await own(frame, name: "Paged", items: [first, late])
      let route = frame.library
      route.lists.route.modes.addBooks(list)
      route.update(frame.graph.owner.uiState)
      let page = ListPages(items: [first, extra, late])
      let window = LibraryGridPagingWindow(
        config: .init(pageSize: 1, prefetchDistance: 1, enablePlaceholders: false, initialLoadSize: 2)
      ) { page }
      var input = LibraryScreenInput(source: .LOCAL, browseContextKey: "pages")
      route.listInput(&input)
      let screen = route.makeScreen(input, paging: window)
      try await window.refresh()
      screen.pagingWindowChanged()
      try #require(screen.selectedIds == [first.id])
      screen.toggle(first)
      screen.toggle(extra)
      try await window.access(1)
      screen.pagingWindowChanged()
      #expect(ModelStringSet(screen.selectedIds) == [extra.id, late.id])
      let edits = route.lists.adding.changes
      #expect(edits.shown.map(\.id) == [first.id, extra.id])
      #expect(edits.picked.map(\.id) == [extra.id])

      screen.selectAll()
      screen.toggle(extra)
      screen.pagingWindowChanged()
      #expect(ModelStringSet(screen.selectedIds) == [first.id, late.id])
      #expect(route.lists.adding.changes.shown.isEmpty)
      route.doneAddingBooks(screen)
      #expect(route.lists.state.openListId == list.id)
    }
  }

  @Test func cancelDiscardsEditsEvenIfSameListReopensBeforeRender() async throws {
    try await withFrame { frame, directory in
      let book = try await imported(frame, directory)
      let owner = frame.graph.owner
      owner.openLibrarySource(.LOCAL)
      let list = try await own(frame, name: "Reopen", items: [book])
      let route = frame.library
      route.lists.route.modes.addBooks(list)
      route.update(owner.uiState)
      let screen = try #require(route.home)
      screen.toggle(book)
      try #require(screen.selectedIds.isEmpty)
      route.cancelAdding(screen)
      #expect(!route.lists.adding.askingToSave && route.lists.state.libraryMode == nil)
      route.lists.route.modes.addBooks(list)
      route.update(owner.uiState)
      #expect(screen.selectedIds == [book.id])
      #expect(route.lists.adding.changes.shown.isEmpty)
    }
  }
}

private struct ListPages: LibraryGridRootsPagingSource {
  let items: [ReadableItem]
  func load(key: Int?, loadSize: Int) async throws -> LibraryGridRootsPage {
    let start = key ?? 0
    let end = min(start + loadSize, items.count)
    return .init(
      data: Array(items[start..<end]), prevKey: start == 0 ? nil : start,
      nextKey: end == items.count ? nil : end, itemsBefore: start, itemsAfter: items.count - end)
  }
  func invalidations() -> AsyncThrowingStream<Void, Error> {
    AsyncThrowingStream { $0.yield(()); $0.finish() }
  }
}
