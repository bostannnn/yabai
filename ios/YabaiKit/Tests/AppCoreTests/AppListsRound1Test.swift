import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureSettings
import Foundation
import Testing

@MainActor struct AppListsRound1Test {
  @Test(arguments: [true, false])
  func disconnectedFilterSelectAllThenHideWritesNothing(routeFirst: Bool) async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    try await h.observe()
    let route = ListsRoute(model: h.model, app: h, scope: h.scope, toast: h.toast, onListItemSelected: { _, _ in })
    route.state.filter = .Server(.KAVITA)
    let first = try route.update {}
    let screen = try ListsScreenState(catalog: first.catalog, route: route.state, actions: route.actions)
    route.bar.selectSeveral()
    #expect(route.state.selectableIds == [h.reading.shelf.id])
    h.uiState = h.uiState.withConnection(.KAVITA, RemoteSourceConnectionUiState(source: .KAVITA))
    try await h.model.refreshCatalog(h.model.catalogInputs(h.uiState))
    let data = try #require(h.model.catalogData)
    let catalog: ListsCatalog
    if routeFirst {
      catalog = try route.update {}.catalog
    } else {
      catalog = ListsCatalog(
        own: orderedForScreen(data.stored, data.stalled, data.finished.list), server: data.shelves,
        preferences: h.model.preferences, showing: h.model.choices.showing,
        progressByItemId: h.uiState.progressByItemId, sourceOrder: h.uiState.sourceOrder)
    }
    try screen.update(catalog: catalog, underWay: nil, itemsById: data.itemsById, choices: h.model.choices)
    if !routeFirst { _ = try route.update {} }
    #expect(screen.shown == .All)
    #expect(route.state.filter == .Server(.KAVITA))
    #expect(catalog.visibleOf(.All).map(\.id) == [UserListIds.WantToRead, h.magic.shelf.id, h.shelf.shelf.id])
    #expect(route.state.selectableIds.isEmpty)
    screen.selectAll()
    #expect(route.state.selection == [])
    screen.hideSelection()
    try await drainReaderScope(h.scope)
    #expect(h.prefs.calls.value.isEmpty)
    #expect(h.messages.isEmpty)
  }

  @Test(arguments: [false, true])
  func cancelledRefreshLeavesTitleOrderWithoutSaveToastOrOpen(explicitOpen: Bool) async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let dao = ServerListDao(database: h.dao.database)
    let client = Round1Client(sourceType: .GRIMMORY, kind: .ServerMagicShelf)
    let model = h.owner([RoomServerShelfStore(dao: dao, client: client)])
    h.uiState.selectedSource = .GRIMMORY
    h.uiState.sourceItems = h.uiState.items.filter { $0.sourceType == .GRIMMORY }
    let choice = model.saveFiltersChoice(.init(readingStatuses: [.IN_PROGRESS]), h.uiState)
    let open: ListCallback = { model.routeState.openList($0) }
    let server = try #require(choice.servers.first)
    model.saveFiltersAsList(choice, name: "In progress", server: server,
                            onDismiss: {}, onOpenList: open, onCreated: explicitOpen ? open : nil, toast: h.toast)
    try await drainReaderScope(h.scope)
    let row = try #require(try await dao.getList(listId: h.magic.shelf.id))
    #expect(client.calls.value == ["create In progress", "fetch 9"])
    #expect(row.orderMode == "Title")
    #expect(h.messages.isEmpty)
    #expect(model.routeState.openListId == nil)
  }

  @Test func responseFromKavitaPreservesRefusalThroughOwnerAndKeepsTransportGeneric() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let dao = ServerListDao(database: h.dao.database)
    let client = Round1Client()
    let model = h.owner([RoomServerShelfStore(dao: dao, client: client)])
    for name in ["Akira", "Dune"] {
      model.createServerList(.KAVITA, name: name, items: [], onCreated: { model.routeState.openList($0) },
                             onFailure: shelfFailureToast(h.toast))
    }
    try await drainReaderScope(h.scope)
    #expect(h.messages.map(\.text) == [
      "Kavita didn't save that: Kavita request failed (403 Forbidden): Read only",
      "Couldn't reach Kavita, so nothing changed.",
    ])
    #expect(model.routeState.openListId == nil)
    #expect(try await dao.getLists(sourceType: SourceType.KAVITA.rawValue).isEmpty)
  }

  @Test func pageAfterOwnershipRefreshUpdatesAddBooksAndSelection() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let dao = ServerListDao(database: h.dao.database)
    let store = RoomServerShelfStore(dao: dao, client: Round1Client())
    try await store.refresh(force: true)
    let model = h.owner([store])
    h.observers.launch { await model.observeLists() }
    try await pendingUntil { model.shelves?.first?.itemIds.count == 2 }
    let route = ListsRoute(model: model, app: h, scope: h.scope, toast: h.toast, onListItemSelected: { _, _ in })
    let id = h.reading.shelf.id
    route.state.openList(id)
    let initial = try route.update {}
    let page = try initial.page(try #require(route.state.openListSnapshot), route: route, onFilters: { _ in })
    try await drainReaderScope(h.scope)
    #expect(page.canSelect)
    let add = try #require(page.onAddBooks)
    let changeSelection = page.onSelectionChange
    let book = try #require(page.books.first)
    let select = try #require(page.bookMenu(book, context: .init(), onDeleteImported: nil).first { $0.title == "Select" })
    var row = try #require(try await dao.getList(listId: id))
    for owned in [false, true] {
      row.isOwned = owned
      row.isPublic = true
      try await dao.upsertList(list: row)
      try await pendingUntil { model.shelves?.first?.remote.isOwned == owned }
      try await model.refreshCatalog(model.catalogInputs(h.uiState))
      let updated = try route.update {}
      let list = try #require(route.state.openListSnapshot)
      try page.update(list: list, books: list.books(updated.data.itemsById, h.uiState.progressByItemId))
      route.bar.synchronize(page)
      #expect(page.canSelect == owned)
      #expect((page.onAddBooks != nil) == owned)
      #expect(route.bar.menu().contains { $0.id == "add" } == owned)
      let menu = page.bookMenu(book, context: .init(), onDeleteImported: nil)
      #expect(menu.contains { $0.title == "Select" } == owned)
      if owned {
        menu.first { $0.title == "Select" }?.action()
        #expect(route.state.bookSelection == [listIssue(1).id])
      } else {
        add()
        select.action()
        changeSelection([book.entry.itemId])
        #expect(route.state.libraryMode == nil)
        #expect(page.selection == nil && route.state.bookSelection == nil)
      }
    }
  }

  @Test func independentStoresFinishDuneWhileAkiraWaitsAndKeepSameStoreOrder() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let gate = ReaderTestGate()
    defer { gate.open() }
    let client = Round1Client(gate: gate)
    let store = RoomServerShelfStore(dao: ServerListDao(database: h.dao.database), client: client)
    let model = h.owner([store, h.shelf])
    let failure = shelfFailureToast(h.toast)
    model.createServerList(.KAVITA, name: "Akira", items: [], onFailure: failure)
    try await pendingUntil { client.calls.value == ["create Akira"] }
    model.createServerList(.KAVITA, name: "Saga", items: [], onFailure: failure)
    model.createServerList(.GRIMMORY, name: "Dune", items: [], onCreated: { h.events.append($0) }, onFailure: failure)
    model.markPageOpened(h.shelf.shelf.id)
    try await pendingUntil { !h.prefs.calls.value.isEmpty }
    try await pendingUntil { !h.events.isEmpty }
    #expect(h.shelf.calls.value == ["Dune"])
    #expect(h.events == [h.shelf.shelf.id])
    #expect(client.calls.value == ["create Akira"])
    gate.open()
    try await drainReaderScope(h.scope)
    #expect(client.calls.value == ["create Akira", "create Saga"])
    #expect(h.messages.isEmpty)
  }

  @Test nonisolated func listsCoordinatorStaysUnder250LinesIncludingExtensions() throws {
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/AppCore")
    var count = 0
    for url in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
      where url.pathExtension == "swift"
    {
      var inOwner = false
      for line in try String(contentsOf: url, encoding: .utf8).split(separator: "\n") {
        if line.contains("class AppListsViewModel {") || line.hasPrefix("extension AppListsViewModel {") {
          inOwner = true
        }
        guard inOwner else { continue }
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty && !trimmed.hasPrefix("//") { count += 1 }
        if line == "}" { inOwner = false }
      }
    }
    #expect(count > 0)
    #expect(count < 250)
  }
}

private extension ListsHarness {
  func owner(_ stores: [any ServerShelfStore]) -> AppListsViewModel {
    AppListsViewModel(store: store, serverLists: ServerListStores(all: stores), serverWantToRead: mirror,
                      listPreferences: prefs, scope: scope)
  }
}

private struct Round1Client: ServerShelfClient {
  var sourceType = SourceType.KAVITA
  var kind = UserListKind.ServerReadingList
  var gate: ReaderTestGate?
  let calls = CurrentValueFlow<[String]>([])
  func record(_ call: String) { calls.update { $0.append(call) } }

  func fetchShelves() async throws -> [RemoteShelfContents]? {
    [.init(shelf: .init(remoteId: "8", name: "Akira", itemCount: 2), itemIds: [listIssue(1).id, listIssue(2).id])]
  }
  func fetchItems(remoteId: String) async throws -> [String] {
    record("fetch \(remoteId)")
    if kind == .ServerMagicShelf { throw URLError(.cancelled) }
    return [listIssue(1).id, listIssue(2).id]
  }
  func createRuled(name: String, rules: ListRules) async throws -> RemoteShelf {
    record("create \(name)")
    return RemoteShelf(remoteId: "9", name: name)
  }
  func createShelf(name: String) async throws -> RemoteShelf {
    record("create \(name)")
    if let gate {
      if name == "Akira" { try await gate.wait(); throw URLError(.cancelled) }
      return RemoteShelf(remoteId: "11", name: name)
    }
    if name == "Dune" { throw URLError(.notConnectedToInternet) }
    throw ListsError.illegalState("Kavita request failed (403 Forbidden): Read only")
  }
  func renameShelf(shelf: RemoteShelf, name: String) async throws -> RemoteShelf { throw PersistenceTestError.expected }
  func deleteShelf(remoteId: String) async throws { throw PersistenceTestError.expected }
  func setOnShelf(remoteId: String, itemIds: [String], onShelf: Bool) async throws { throw PersistenceTestError.expected }
}
