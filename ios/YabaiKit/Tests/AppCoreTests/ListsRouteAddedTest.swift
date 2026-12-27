import AppCore
import CoreModel
import FeatureLists
import Testing

@MainActor struct ListsRouteAddedTest {
  @Test func addedPendingPageOffersPreferencesThenClosesOnlyIfStillMissing() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let route = ListsRoute(model: h.model, app: h, scope: h.scope, toast: h.toast, onListItemSelected: { _, _ in })
    route.state.openList("new")
    _ = try route.update {}
    #expect(route.bar.menu().map(\.id) == ["pin", "hide"])
    try await h.observe()
    try await h.model.refreshCatalog(h.model.catalogInputs(h.uiState))
    _ = try route.update {}
    route.state.openList(h.reading.shelf.id)
    _ = try route.update {}
    try await drainReaderScope(h.scope)
    #expect(route.state.openListId == h.reading.shelf.id)
    route.state.openList("deleted")
    _ = try route.update {}
    #expect(route.state.openListId == "deleted")
    try await drainReaderScope(h.scope)
    #expect(route.state.openListId == nil)
  }

  @Test func aClosingPageCannotReplaceTheNextListsSelection() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    try await h.observe()
    let route = ListsRoute(model: h.model, app: h, scope: h.scope, toast: h.toast, onListItemSelected: { _, _ in })
    route.state.openList(h.reading.shelf.id)
    let context = try route.update {}
    let list = try #require(route.state.openListSnapshot)
    let page = try context.page(list, route: route, onFilters: { _ in })
    page.select([listIssue(1).id])
    #expect(route.state.bookSelection == [listIssue(1).id])
    route.state.openList("next")
    route.state.bookSelection = ["other"]
    try page.update(list: list, books: [])
    route.bar.synchronize(page)
    #expect(route.state.bookSelection == ["other"])
  }

  @Test func addedSelectionRemovalAndUndoKeepTheServerDraftOrder() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    try await h.observe()
    let route = ListsRoute(model: h.model, app: h, scope: h.scope, toast: h.toast, onListItemSelected: { _, _ in })
    route.state.openList(h.reading.shelf.id)
    _ = try route.update {}
    try await drainReaderScope(h.scope)
    h.reading.calls.set([])
    let picked: ModelStringSet = [listIssue(1).id]
    route.state.bookSelection = picked
    h.reading.removalGate.set(true)
    route.bar.changeBooks(picked, remove: true)
    #expect(route.state.bookSelection == nil)
    #expect(h.messages.first?.text == "1 book removed")
    try await pendingUntil { h.reading.calls.value.last == "remove" }
    h.messages.first?.onAction?()
    #expect(h.reading.calls.value == ["rename", "remove"])
    h.reading.removalGate.set(false)
    try await drainReaderScope(h.scope)
    #expect(h.reading.calls.value == ["rename", "remove", "reorder", "membership", "page", "reorder"])
  }

  @Test func addedAddToListHostFiltersShelvesAndRefreshesWhenEligibleServerChanges() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    try await h.observe()
    let host = AddToListHost(model: h.model, toast: h.toast)
    let library = h.uiState.items
    let connected = connectedListServers(h.uiState)
    let dune = try #require(library.last)
    try host.update(items: [dune], libraryItems: library, connectedSources: connected)
    #expect(host.choices.servers == [.shelf(.GRIMMORY)])
    #expect(host.sheet.sections.flatMap(\.rows).map(\.list.kind) == [.WantToRead, .ServerShelf])
    try host.update(items: [dune], libraryItems: library, connectedSources: connected)
    try host.update(items: [dune, listIssue(1)], libraryItems: library, connectedSources: connected)
    #expect(host.choices.servers.isEmpty)
    #expect(host.choices.wantToReadNote == "Also on Kavita's Want to read")
    #expect(host.choices.subtitle == "2 books go into it, in your order.")
    try host.update(items: [listIssue(1)], libraryItems: library, connectedSources: connected)
    #expect(host.choices.servers == [.readingList(.KAVITA)])
    #expect(host.sheet.sections.flatMap(\.rows).map(\.list.kind) == [.WantToRead, .ServerReadingList])
    try await drainReaderScope(h.scope)
    #expect(h.reading.calls.value == ["refresh", "refresh"])
  }
}
