import CoreModel
import FeatureLists
import GRDB
import Testing
@testable import AppCore

@MainActor struct RecoveryTests {
  @Test func backWhileTrimmingRejectsReadNext() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let app = h.owner
    let first = akiraIssue(1), next = akiraIssue(2)
    app.onItemSelected(first)
    app.restoreReaderListContext(.init(listId: "list", title: "Reading", itemIds: [first.id, next.id]))
    try #require(app.uiState.selectedItem == first)
    h.pages.holdTrim.set(true)
    let release = Task { @MainActor in
      defer { h.pages.holdTrim.set(false) }
      try await libraryWait { !h.pages.trims.value.isEmpty }
      try await drainReaderScope(h.scope)
      #expect(app.uiState.selectedItemId == first.id)
    }
    app.onReaderNextRequested()
    try await app.onBackPressed()
    try await release.value
    #expect(app.uiState.activeReader == nil)
  }

  @Test(arguments: ["create", "smart", "manual"])
  func failedLocalSaveKeepsDraftAndAllowsRetry(kind: String) async throws {
    let h = try ListsHarness()
    defer { h.stop() }
    let bar = ListsTopBar(model: h.model, toast: h.toast)
    let state = h.model.routeState
    var smart = SmartListDraft(name: "Trips", rules: .init(rules: [.init(field: .Pages, operator: .Under, high: 200)]))
    if kind == "manual" {
      let id = try await h.store.createList(name: "Old")
      state.editDraft = .init(listId: id, name: "Trips", description: "Notes", order: .Custom, itemIds: [])
    } else {
      if kind == "smart" { smart.listId = try await h.store.createSmartList(name: "Old", spec: smart.spec) }
      state.smartDraft = smart
    }
    let edit = state.editDraft, rules = state.smartDraft
    try await h.dao.database.write {
      try $0.execute(sql: """
        CREATE TEMP TRIGGER failSave BEFORE INSERT ON user_lists
        BEGIN SELECT RAISE(ABORT, 'write failed'); END
        """)
    }
    bar.save()
    #expect(state.saving)
    try await drainReaderScope(h.scope)
    #expect(!state.saving)
    #expect(state.editDraft == edit && state.smartDraft == rules)
    #expect(h.messages.count == 1 && h.messages.first?.isError == true)
    if let id = edit?.listId ?? rules?.listId {
      #expect(try await h.dao.getList(listId: id)?.name == "Old")
    }
    try await h.dao.database.write { try $0.execute(sql: "DROP TRIGGER failSave") }
    bar.save()
    try await drainReaderScope(h.scope)
    #expect(!state.saving && !state.isEditing)
    let id = try #require(edit?.listId ?? rules?.listId ?? state.openListId)
    #expect(try await h.dao.getList(listId: id)?.name == "Trips")
  }

  @Test(arguments: [false, true])
  func cacheFailureKeepsConnection(signIn: Bool) async throws {
    let f = RemoteSourceTestFixture()
    f.libraries.failWrite.withLock { $0 = true }
    let controller = f.factory.create(f.kavita)
    if signIn {
      controller.connect(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    } else {
      controller.refresh(stateProvider: f.stateProvider, updateState: f.updateState, scope: f.scope)
    }
    try await f.drain()
    let connection = f.state.connection(.KAVITA)
    #expect(!connection.isConnecting && connection.activeAction == nil)
    #expect(connection.hasStoredSession && !connection.isError)
    #expect(connection.availableLibraries == [comicsLibrary])
    #expect(f.pages.clearedSourceTypes == [.KAVITA])
  }

  @Test func sameShelvesCanRunAfterFailure() async throws {
    let calls = CurrentValueFlow(0)
    let d = try LibraryStateDriver(.init(selectedSource: .KAVITA), resolver: TestShelfResolver { _ in
      calls.update { $0 += 1 }
      if calls.value == 1 { throw PersistenceTestError.expected }
      return nil
    })
    try d.change { $0.items = [libraryBook()] }
    try await d.drain()
    #expect(calls.value == 1 && d.published.isEmpty)
    try d.change { _ in }
    try await d.drain()
    #expect(calls.value == 2 && d.state.visibleItems.count == 1)
  }
}
