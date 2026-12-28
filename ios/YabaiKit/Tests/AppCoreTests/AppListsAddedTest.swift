import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import Foundation
import Testing

@MainActor struct AppListsAddedTest {
  @Test func failedInsertRetriesOnceThenAcceptsSameInput() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let book = listIssue(1)
    let id = try await h.store.createList(name: "Next", items: [book])
    try await h.store.setKeepNextDownloaded(listId: id, keep: true)
    try await h.observe()
    let effect = AppListDownloads(model: h.model, scope: h.scope, sleep: { _ in })
    var reports: [KeepDownloadedCallback] = []
    try await effect.update(h.uiState) { _, report in reports.append(report) }?.value
    let first = try #require(reports.first)
    first(.failed(nil))
    try await drainReaderScope(h.scope)
    try #require(reports.count == 2)
    reports.last?(.failed(nil))
    try await drainReaderScope(h.scope)
    #expect(reports.count == 2)
    var accepted: [String] = []
    try await effect.update(h.uiState) { items, report in
      accepted = items.map(\.id)
      report(.accepted(accepted))
    }?.value
    #expect(accepted == [book.id])
  }

  @Test func keepDownloadedSplitsServersAndSkipsActiveBooks() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let first = listIssue(1), active = listIssue(2)
    let other = try #require(h.uiState.items.last).copy { $0.remoteId = "3" }
    h.uiState.items = [first, active, other]
    h.uiState.downloadingRemoteItemIds = [active.id]
    let id = try await h.store.createList(name: "Next", items: h.uiState.items)
    try await h.store.setKeepNextDownloaded(listId: id, keep: true)
    try await h.observe()
    let effect = AppListDownloads(model: h.model, scope: h.scope, sleep: { _ in })
    var batches: [[String]] = []
    try await effect.update(h.uiState) { items, report in
      batches.append(items.map(\.id))
      report(.accepted(items.map(\.id)))
    }?.value
    #expect(batches == [[first.id], [other.id]])
  }

  @Test func addedEagerInitialValuesAndArrivalInStoreOrder() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let model = h.model
    #expect(model.lists.isEmpty)
    #expect(model.shelves == nil)
    #expect(model.choices == ListsChoices())
    #expect(model.preferences.isEmpty)
    #expect(model.finishedLists == nil)
    try await h.observe()
    #expect(model.lists.map(\.kind) == [.WantToRead])
    #expect(model.shelves?.map(\.kind) == [.ServerReadingList, .ServerMagicShelf, .ServerShelf])
    #expect(model.preferences["pinned"]?.isPinned == true)
    #expect(model.choices.showing.hideCollections)
    #expect(model.finishedLists == [])
    let inputs = model.catalogInputs(h.uiState)
    #expect(model.memberships(listIssue(1)).isEmpty)
    try await model.refreshCatalog(inputs)
    #expect(model.memberships(listIssue(1)).count == 1)
    let cached = try model.initialCatalog(inputs)
    try await model.refreshCatalog(model.catalogInputs(h.uiState))
    #expect(model.catalogData === cached)
    h.uiState.locallyAvailableRemoteItemIds.insert(listIssue(2).id)
    let changed = model.catalogInputs(h.uiState)
    #expect(try model.initialCatalog(changed) === cached)
    try await model.refreshCatalog(changed)
    #expect(model.catalogData !== cached)
  }

  @Test func addedPinHideAndPageOpenedAreWrittenInCallOrder() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let id = h.reading.shelf.id
    h.model.setPinned([id], pinned: true)
    h.model.setHidden([id], hidden: true)
    h.model.markPageOpened(id)
    h.model.setHidden([id], hidden: false)
    try await drainReaderScope(h.scope)
    #expect(h.prefs.calls.value == ["pin \(id) true", "hide \(id) true", "open \(id)", "hide \(id) false"])
  }

  @Test func addedServerFailureToastAndBothCancellations() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let item = listIssue(1)
    let list = try h.reading.shelf.toUserList([item.id: item])
    for failure in 1...4 {
      h.reading.failure.set(failure)
      h.model.setInList(list, items: [item], inList: false, onFailure: shelfFailureToast(h.toast))
      try await drainReaderScope(h.scope)
    }
    #expect(h.reading.calls.value.count == 4)
    #expect(h.messages.map(\.text) == ["Kavita didn't save that: Read only", "Couldn't reach Kavita, so nothing changed."])
    #expect(h.messages.allSatisfy { $0.isError })
  }

  @Test func addedWantToReadKeepsTheSeriesUntilItsLastIssueLeaves() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let a = listIssue(1), b = listIssue(2)
    try await h.observe()
    try await h.store.addItems(listId: UserListIds.WantToRead, items: [a, b])
    try await pendingUntil { h.model.lists.first?.entries.count == 2 }
    h.model.catalog = [a.id: a, b.id: b]
    h.model.setInList(try #require(h.model.lists.first), items: [a], inList: false)
    try await drainReaderScope(h.scope)
    #expect(h.mirror.removed.value.isEmpty)
    try await pendingUntil { h.model.lists.first?.entries.map(\.itemId) == [b.id] }
    h.model.setInList(try #require(h.model.lists.first), items: [b], inList: false)
    try await drainReaderScope(h.scope)
    #expect(h.mirror.removed.value == [["series-7"]])
    #expect(try await h.dao.getEntries(listId: UserListIds.WantToRead).isEmpty)
  }

  @Test func addedKeepDownloadedAsksOnceAcrossEffectsInOneRun() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let a = listIssue(1), b = listIssue(2)
    let id = try await h.store.createList(name: "Read next", items: [a, listIssue(3, local: true), b])
    try await h.store.setKeepNextDownloaded(listId: id, keep: true)
    try await h.observe()
    var queued: [[String]] = []
    let delays = CurrentValueFlow<[Int64]>([])
    let effect = AppListDownloads(model: h.model, scope: h.scope, sleep: { ms in delays.update { $0.append(ms) } })
    h.uiState.locallyAvailableRemoteItemIds = [b.id]
    @MainActor func enqueue(_ items: [ReadableItem], report: @escaping KeepDownloadedCallback) {
      queued.append(items.map(\.id))
      report(.accepted(items.map(\.id)))
    }
    try await effect.update(h.uiState, onQueue: enqueue)?.value
    h.uiState.locallyAvailableRemoteItemIds = []
    try await effect.update(h.uiState, onQueue: enqueue)?.value
    effect.stop()
    try await effect.update(h.uiState, onQueue: enqueue)?.value
    #expect(delays.value == [1000, 1000, 1000])
    #expect(queued == [[a.id], [b.id]])
  }

  @Test func addedCblFileCreatesLocalOrderBeforeResultToast() async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("Akira.\(UUID().uuidString).cbl")
    defer { try? FileManager.default.removeItem(at: url) }
    let xml = """
      <?xml version="1.0" encoding="utf-8"?>
      <ReadingList><Name>Akira &amp; friends</Name><Books>
        <Book Series="Akira" Number="2" Volume="1982" Year="1983"/>
        <Book Series="Akira" Number="3" Volume="1982" Year="1983"/>
        <Book Series="Akira" Number="1" Volume="1982" Year="1982"/>
      </Books></ReadingList>
      """
    try Data(xml.utf8).write(to: url)
    try await h.model.importCbl(url, library: { h.uiState.items }, onCreated: { h.events.append($0) },
                                toast: { h.events.append($0.text) })
    try await drainReaderScope(h.scope)
    let id = try #require(h.events.first)
    #expect(h.events == [id, "Imported all 3 issues"])
    let row = try #require(try await h.dao.getList(listId: id))
    #expect(row.name == "Akira & friends")
    #expect(row.kind == "User")
    let entries = try await h.dao.getEntries(listId: id)
    #expect(entries.map(\.itemId) == [listIssue(2).id, listIssue(3, local: true).id, listIssue(1).id])
    try Data("invalid".utf8).write(to: url)
    try await h.model.importCbl(url, library: { [] }, onCreated: { _ in Issue.record("Invalid order") }, toast: h.toast)
    #expect(h.messages.map(\.text) == ["That file isn't a reading order (.cbl)"])
  }

  @Test func addedReaderContextSavedOnceAndRestoredOnlyForAMember() throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let a = listIssue(1), b = listIssue(2)
    let list = try h.reading.shelf.toUserList([a.id: a, b.id: b])
    var ui = AppUiState(selectedItemId: a.id, activeReader: .CBZ)
    h.model.openBookFromList(list, item: a) { item, context in
      #expect(item == a)
      ui.readerListContext = context
    }
    let saver = AppReaderListContextSaver()
    saver.update(ui) { _ in Issue.record("already reading") }
    let snapshot = saver.save()
    #expect(snapshot == [list.id, "Akira", a.id, b.id])
    let restored = AppReaderListContextSaver(restoring: snapshot)
    var reopened = AppUiState()
    restored.update(reopened) { _ in Issue.record("too soon") }
    reopened.activeReader = .CBZ
    reopened.selectedItemId = a.id
    restored.update(reopened) { reopened.restoreReaderListContext($0) }
    #expect(reopened.readerListContext == ui.readerListContext)
    reopened.readerListContext = nil
    reopened.selectedItemId = b.id
    restored.update(reopened) { _ in Issue.record("second reader") }
    #expect(restored.save().isEmpty)
    reopened.selectedItemId = "local:unrelated"
    AppReaderListContextSaver(restoring: snapshot).update(reopened) { reopened.restoreReaderListContext($0) }
    #expect(reopened.readerListContext == nil)
    #expect(AppReaderListContextSaver(restoring: ["bad"]).save().isEmpty)
  }
}
