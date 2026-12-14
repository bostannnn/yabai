import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import Testing

@testable import YabaiApp

extension AppListsHostsTests {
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
        #expect(route.lists.adding.changes(in: screen).shown.isEmpty)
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
      let edits = route.lists.adding.changes(in: screen)
      #expect(edits.shown.map(\.id) == [first.id, extra.id])
      #expect(edits.picked.map(\.id) == [extra.id])

      screen.selectAll()
      screen.toggle(extra)
      screen.pagingWindowChanged()
      #expect(ModelStringSet(screen.selectedIds) == [first.id, late.id])
      #expect(route.lists.adding.changes(in: screen).shown.isEmpty)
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
      route.lists.route.modes.addBooks(list)
      route.update(owner.uiState)
      #expect(screen.selectedIds == [book.id])
      #expect(route.lists.adding.changes(in: screen).shown.isEmpty)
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
