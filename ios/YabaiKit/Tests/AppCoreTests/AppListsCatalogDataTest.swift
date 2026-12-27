import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureSettings
import Testing

struct AppListsCatalogDataTest {
  private let book = ReadableItem(
    id: "book-1", sourceType: .KAVITA, libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"),
    remoteId: "book-1", title: "Left Behind", format: .EPUB)
  private let ownList = UserList(
    id: "list-1", name: "Mine", description: nil, kind: .User, order: .Custom, hideFinished: false,
    createdAtEpochMillis: 1, updatedAtEpochMillis: 1, lastOpenedAtEpochMillis: 0, entries: [])
  private var ui: AppUiState {
    AppUiState(items: [book], progressByItemId: [
      book.id: ItemProgressSummary(label: "Continue", fraction: 0.4,
                                   lastReadAtEpochMillis: currentEpochMillis() - 365 * 86_400_000)
    ], connections: [.KAVITA: RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)])
  }

  @Test("catalog data holds what the Lists screen used to work out as it opened")
  func catalogDataHoldsWhatTheListsScreenUsedToWorkOutAsItOpened() throws {
    let data = try ListsCatalogInputs(stored: [ownList], storedShelves: [], uiState: ui).catalogData()
    #expect(data.itemsById[book.id] == book)
    #expect(data.stored.map(\.id) == [ownList.id])
    #expect(data.stalled.kind == .Stalled)
    #expect(data.stalled.entries.map(\.itemId) == [book.id])
    #expect(data.shelves.isEmpty)
  }

  @Test("kept catalog data is reused for the same lists and catalog, and worked out again for a new catalog")
  func keptCatalogDataIsReusedForTheSameListsAndCatalogAndWorkedOutAgainForANewCatalog() throws {
    var state = ui
    let lists = [ownList], shelves: [ServerShelf] = []
    func inputs() -> ListsCatalogInputs {
      ListsCatalogInputs(stored: lists, storedShelves: shelves, uiState: state)
    }
    let data = try inputs().catalogData()
    #expect(data.isFor(inputs()))
    state.items = [book]
    #expect(!data.isFor(inputs()))
  }
}

extension AppListsCatalogDataTest {
  @MainActor @Test func theFirstDrawerWaitsForBooksShelvesAndTheirLists() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    func waiting() -> Bool { if case .waiting = h.model.startDrawer(h.uiState) { true } else { false } }
    #expect(waiting())
    _ = try await h.store.createList(name: "Mine", items: [listIssue(1)])
    try await h.observe()
    try await h.model.refreshCatalog(h.model.catalogInputs(h.uiState))
    #expect(waiting())
    h.uiState.hydratedSources = ModelOrderedSet(SourceType.allCases)
    guard case .ready(let drawer, let books) = h.model.startDrawer(h.uiState) else {
      Issue.record("The drawer is not ready")
      return
    }
    let shown = try drawer.overview()
    #expect(shown.yours.contains { $0.name == "Mine" })
    #expect(shown.servers.flatMap(\.lists).contains { $0.name == "Akira" })
    #expect(books[listIssue(1).id] != nil)
    // The books changed and the lists are not worked out again yet.
    h.uiState.items = [listIssue(1)]
    #expect(waiting())
    h.uiState.topLevel = .Journal
    guard case .elsewhere = h.model.startDrawer(h.uiState) else {
      Issue.record("Somewhere else the drawer isn't needed")
      return
    }
  }

  @Test func aFinishedComicSeriesIsFoundByItsId() throws {
    let issues = ["1", "2"].map { number in
      book.copy {
        $0.id = "kavita:item:" + number
        $0.libraryId = "kavita:1"
        $0.title = "Saga " + number
        $0.format = .CBZ
        $0.kind = .COMIC
        $0.remoteFileType = "7"
      }
    }
    let read = ItemProgressSummary(label: "Finished", fraction: 1, lastReadAtEpochMillis: 1, isFinished: true)
    let input = AppUiState(items: issues + [book], progressByItemId: ModelStringMap(issues.map { ($0.id, read) }))
    let data = try ListsCatalogInputs(stored: [], storedShelves: [], uiState: input).catalogData()
    #expect(data.finished.list.entries.count == 1)
    let entry = try #require(data.finished.list.entries.first)
    #expect(data.itemsById[entry.itemId]?.issueCount == 2)
  }

  @MainActor @Test func tappingFinishedSeriesOpensIssues() throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let read = ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
    h.uiState.progressByItemId = [listIssue(1).id: read, listIssue(2).id: read]
    var opened: ReadableItem?
    let route = ListsRoute(model: h.model, app: h, scope: h.scope, toast: h.toast,
      onListItemSelected: { _, _ in Issue.record("Opened an individual book") }, onOpenSeries: { opened = $0 })
    let issue = listIssue(1)
    h.uiState.journalSnapshot.entries = [
      ItemJournalEntry(itemId: issue.id, sourceType: issue.sourceType, libraryId: issue.libraryId,
                       itemTitle: issue.title, coverUrl: nil, itemKind: issue.kind, format: issue.format,
                       rating: 7, reviewText: "", reviewedAtEpochMillis: nil, updatedAtEpochMillis: 1)
    ]
    let closed = try route.update {}
    #expect(closed.ratings.isEmpty)
    route.state.openList(UserListIds.Finished)
    let result = try route.update {}
    let list = try #require(route.state.openListSnapshot)
    #expect(list.kind == .Finished)
    let page = try result.page(list, route: route, onFilters: { _ in })
    let only = try #require(page.books.first)
    #expect(page.books.count == 1 && only.isFinished)
    #expect(result.ratings[only.entry.itemId]?.mark == "Avg 3.5 ★")
    h.uiState.journalSnapshot.entries[0].rating = 9
    let changed = try route.update {}
    #expect(changed.ratings[only.entry.itemId]?.mark == "Avg 4.5 ★")
    route.openBook(list, only)
    #expect(opened?.isSeriesContainer() == true && opened?.issueCount == 2)
  }
}
