import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import Testing

@MainActor struct AppListHostsAddedTest {
  @Test func addedAddingUsesSnapshotAndReturnsToTheListAfterBothWrites() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let a = listIssue(1), b = listIssue(2), local = listIssue(3, local: true)
    let id = try await h.store.createList(name: "Akira", items: [a, b])
    try await h.observe()
    let list = try #require(h.model.lists.first { $0.id == id })
    let state = h.model.routeState
    state.openListSnapshot = list
    h.uiState.selectedSource = .LOCAL
    let modes = h.modes
    modes.addBooks(list)
    #expect(state.libraryMode == .AddBooks(listId: id, listName: "Akira", sourceType: .LOCAL, inList: [a.id, b.id], everySource: true))
    #expect(h.events == ["library"])
    try modes.finishAddingBooks(picked: [a, local], shown: [a, b, local])
    #expect(state.libraryMode == nil)
    #expect(state.openListId == id)
    #expect(h.events == ["library", "Lists"])
    try await drainReaderScope(h.scope)
    #expect(try await h.dao.getEntries(listId: id).map(\.itemId) == [a.id, local.id])
    #expect(addBooksSource(try h.reading.shelf.toUserList([:]), h.uiState) == .KAVITA)
  }

  @Test func addedChangeFiltersInstallsBeforeOpeningAndRestoresAfterSaveOrDiscard() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let before = LibraryFilterState(readingStatuses: [.IN_PROGRESS])
    let previous = LibraryFilterState(formats: [.CBZ])
    let after = LibraryFilterState(formats: [.EPUB])
    let spec = smartSpecFromFilters(before, source: .GRIMMORY, sourceItems: [])
    let id = try await h.store.createSmartList(name: "In progress", spec: spec)
    try await h.observe()
    let list = try #require(h.model.lists.first { $0.id == id })
    h.uiState.libraryFiltersBySource[.GRIMMORY] = previous
    let modes = h.modes
    modes.editList(list)
    #expect(h.events == ["filters false", "library"])
    #expect(h.uiState.selectedSource == .GRIMMORY)
    #expect(h.uiState.selectedLibraryFilters == before)
    h.uiState.libraryFiltersBySource[.GRIMMORY] = after
    let panel = try #require(modes.listFilterMode { _ in Issue.record("unexpected save as") })
    #expect(panel.title == list.name && panel.primaryLabel == "Save changes" && panel.cancelLabel == "Discard")
    #expect(panel.primaryEnabled && panel.countBefore == 0)
    let rename = try #require(panel.onSaveNamed)
    rename("  ")
    #expect(h.model.routeState.libraryMode != nil)
    rename("  On the road  ")
    #expect(h.uiState.selectedLibraryFilters == previous)
    #expect(h.events == ["filters false", "library", "filters true", "Lists"])
    #expect(h.model.routeState.libraryMode == nil && h.model.routeState.openListId == id)
    try await drainReaderScope(h.scope)
    let saved = try await h.dao.getList(listId: id)
    #expect(saved?.name == "On the road")
    #expect(try decodeSmartListSpec(saved?.smartFilter)?.filter?.filters == after)
    modes.editList(list)
    modes.listFilterMode { _ in }?.onCancel()
    #expect(h.uiState.selectedLibraryFilters == previous)
    #expect(h.model.routeState.libraryMode == nil)
    modes.pickSmartSource(.GRIMMORY)
    #expect(h.uiState.selectedLibraryFilters.isEmpty)
    let new = try #require(modes.listFilterMode { _ in })
    #expect(!new.primaryEnabled)
    new.onCancel()
    #expect(h.uiState.selectedLibraryFilters == previous)
  }

  @Test func addedSaveFiltersKeepsPicksLocallyAndOnlyRulesOnMagicShelf() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    h.uiState.selectedSource = .GRIMMORY
    h.uiState.sourceItems = h.uiState.items.filter { $0.sourceType == .GRIMMORY }
    let filters = LibraryFilterState(readingStatuses: [.IN_PROGRESS])
    let choice = h.model.saveFiltersChoice(filters, h.uiState)
    let server = try #require(choice.servers.first)
    #expect(server.description == "A magic shelf, also in Grimmory's web app. Grimmory books only.")
    h.model.saveFiltersAsList(choice, name: "Reading", server: nil, onDismiss: { h.events.append("dismiss") },
                              onOpenList: { h.events.append($0) }, toast: h.toast)
    #expect(h.events == ["dismiss"])
    try await drainReaderScope(h.scope)
    let message = try #require(h.messages.first)
    #expect(message.text == "Saved to Lists" && message.actionLabel == "Open")
    message.onAction?()
    let id = try #require(h.events.last)
    let row = try #require(try await h.dao.getList(listId: id))
    let spec = try #require(try decodeSmartListSpec(row.smartFilter))
    #expect(spec.filter == SmartListFilter(sourceType: .GRIMMORY, filters: filters))
    #expect(spec.rules.rules.map(\.field) == [.Source, .Status])
    #expect(row.orderMode == "DateAdded")
    h.model.saveFiltersAsList(choice, name: "Reading", server: server, onDismiss: { h.events.append("dismiss") },
                              onOpenList: { _ in Issue.record("unexpected offer") },
                              onCreated: { h.events.append($0) }, toast: h.toast)
    try await drainReaderScope(h.scope)
    #expect(h.magic.saved.value?.rules.map(\.field) == [.Status])
    #expect(h.magic.calls.value == ["create Reading", "DateAdded"])
    #expect(h.events == ["dismiss", id, "dismiss", h.magic.shelf.id])
    #expect(h.messages.count == 1)
  }

  @Test func addedRouteRefreshesOnceAndPinUndoOnlyUndoesNewPins() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    try await h.observe()
    let route = ListsRoute(model: h.model, app: h, scope: h.scope, toast: h.toast,
                           onListItemSelected: { _, context in h.uiState.readerListContext = context })
    let id = h.reading.shelf.id
    route.state.openList(id)
    let first = try route.update {}
    let second = try route.update {}
    #expect(first.catalog === second.catalog)
    guard case .page(let list) = first.content else { Issue.record("missing page"); return }
    let page = try first.page(list, route: route, onFilters: { _ in })
    page.tap(try #require(page.books.first))
    #expect(h.uiState.readerListContext?.itemIds == [listIssue(1).id, listIssue(2).id])
    #expect(route.bar.menu().map(\.id) == ["add", "select", "rename", "pin", "hide", "delete"])
    route.state.back()
    route.state.selection = ["pinned", id]
    route.actions.onPin([list], true)
    #expect(route.state.selection == nil)
    #expect(h.messages.last?.text == "1 list pinned")
    h.messages.last?.onAction?()
    try await drainReaderScope(h.scope)
    #expect(h.prefs.calls.value == ["open \(id)", "pin \(id) true", "pin \(id) false"])
    #expect(h.reading.calls.value.sorted() == ["page", "refresh"])
    #expect(h.shelf.calls.value == ["refresh"])
    #expect(h.magic.calls.value == ["refresh"])
  }

  @Test func addedHomeReadOpensContextAndFinishedCardGoesToJournalOnce() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let a = listIssue(1), b = listIssue(2)
    let id = try await h.store.createList(name: "Akira", items: [a, b])
    try await h.store.markOpened(listId: id)
    try await h.observe()
    h.uiState.selectedSource = .KAVITA
    h.uiState.progressByItemId[a.id] = .init(label: "Read", fraction: 1, lastReadAtEpochMillis: 100, isFinished: true)
    let home = try await h.model.homeReadingOrderCard(h.uiState, onListItemSelected: { item, context in
      h.uiState.selectedItemId = item.id
      h.uiState.readerListContext = context
    }, onOpenList: { h.events.append($0) })
    let card = try #require(home)
    #expect(card.readLabel == "Read" && card.item == b)
    card.onOpenList()
    #expect(h.events == [id])
    card.onRead()
    #expect(h.uiState.readerListContext?.listId == id)
    let finished = ListFinishedOverFinished(model: h.model)
    finished.update(h.uiState, finishedItem: b, now: { 200 })
    #expect(finished.shown?.books == [a, b])
    finished.done()
    try await pendingUntil { h.model.finishedLists?.count == 1 }
    #expect(h.model.journalFinishedLists(h.uiState).first?.books == [a, b])
    let again = ListFinishedOverFinished(model: h.model)
    again.update(h.uiState, finishedItem: b)
    #expect(again.shown == nil)
  }
}
