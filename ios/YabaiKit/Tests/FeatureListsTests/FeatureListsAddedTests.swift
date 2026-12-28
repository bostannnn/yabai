import CoreDatabase
import CoreModel
import FeatureLibrary
import Foundation
import GRDB
import Synchronization
import Testing

@testable import FeatureLists

struct FeatureListsAddedTests {
  @MainActor @Test("stored STUMP list entries and source choices are ignored and retained")
  func removedSourcePersistence() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = UserListDao(database: db)
    let store = RoomUserListStore(dao: dao, now: { 100 })
    let id = try await store.createList(name: "Kept list", items: [listBook("book")])
    try await db.write { db in
      try db.execute(sql: "UPDATE user_list_entries SET sourceType = 'STUMP' WHERE listId = ?", arguments: [id])
    }
    let lists = try await firstValue(store.lists)
    #expect(lists.first { $0.id == id }?.entries.isEmpty == true)
    #expect(try await dao.getEntries(listId: id).first?.sourceType == "STUMP")
    let prefsDao = ListPreferenceDao(database: db)
    try await prefsDao.upsertSetting(setting: ListSettingEntity(key: "show:hideOthers", value: "STUMP,KAVITA"))
    try await prefsDao.upsertSetting(setting: ListSettingEntity(key: "show:hideEmpty", value: "STUMP,GRIMMORY"))
    let prefs = RoomListPreferencesStore(dao: prefsDao)
    let choices = try await firstValue(prefs.choices)
    #expect(choices.showing.hideOthers == [.KAVITA])
    #expect(choices.showing.hideEmpty == [.GRIMMORY])
    let settings = try await firstValue(mapListsFlow(prefsDao.observeSettings()) { $0 })
    #expect(settings.first { $0.key == "show:hideOthers" }?.value == "STUMP,KAVITA")
    #expect(try decodeSmartListFilter("source=STUMP") == nil)
    #expect(ListsFilter.fromKey("server:STUMP") == .All)
    #expect(ListsRouteState.restore(.init(openListId: nil, searchQuery: nil, filterKey: "server:STUMP")).filter == .All)
  }
  @Test("Added: UserListStore lifecycle over real GRDB DAOs") func lifecycle() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = UserListDao(database: db)
    let clock = CurrentValueFlow<Int64>(100)
    let store = RoomUserListStore(dao: dao, now: { clock.value })
    let prefs = RoomListPreferencesStore(dao: ListPreferenceDao(database: db), now: { clock.value })
    #expect(try await dao.getList(listId: UserListIds.WantToRead) == nil)
    let builtIn = try await firstValue(store.lists)
    #expect(builtIn.map(\.id) == [UserListIds.WantToRead])
    #expect(builtIn.first?.createdAtEpochMillis == 100)
    let id = try await store.createList(
      name: "  Reading order  ", items: [listBook("a"), listBook("b"), listBook("a")])
    #expect(id.hasPrefix("list:"))
    #expect(UUID(uuidString: String(id.dropFirst(5))) != nil)
    #expect(try await dao.getList(listId: id)?.name == "Reading order")
    #expect(try await dao.getEntries(listId: id).map(\.itemId) == ["a", "b"])
    clock.set(200)
    try await store.updateDetails(listId: id, name: " Renamed ", description: "  description  ")
    #expect(try await dao.getList(listId: id)?.name == "Renamed")
    #expect(try await dao.getList(listId: id)?.description == "description")
    try await store.updateDetails(listId: id, name: " \n ", description: "  ")
    #expect(try await dao.getList(listId: id)?.name == "Renamed")
    #expect(try await dao.getList(listId: id)?.description == nil)
    try await store.addItems(listId: id, items: [listBook("b"), listBook("c"), listBook("c")])
    #expect(try await dao.getEntries(listId: id).map(\.itemId) == ["a", "b", "c"])
    try await store.removeItems(listId: id, itemIds: ["b"])
    try await store.reorder(listId: id, orderedItemIds: ["c", "a"])
    #expect(try await dao.getEntries(listId: id).map(\.itemId) == ["c", "a"])
    #expect(try await dao.getEntries(listId: id).map(\.position) == [0, 1])
    try await store.setOrder(listId: id, order: .Title)
    try await store.setHideFinished(listId: id, hideFinished: true)
    try await store.setKeepNextDownloaded(listId: id, keep: true)
    try await store.markOpened(listId: id)
    let row = try #require(try await dao.getList(listId: id))
    #expect(row.orderMode == "Title" && row.hideFinished && row.keepNextDownloaded)
    #expect(row.updatedAtEpochMillis == 200 && row.lastOpenedAtEpochMillis == 200)
    try await prefs.setPinned(listIds: [id], pinned: true)
    try await prefs.setHidden(listIds: [id], hidden: true)
    var preferences = try await firstValue(prefs.preferences)
    #expect(preferences[id]?.hidden == true && preferences[id]?.isPinned == false)
    try await prefs.setPinned(listIds: [id], pinned: true)
    try await prefs.markOpened(listId: id)
    preferences = try await firstValue(prefs.preferences)
    #expect(
      preferences[id]
        == ListPreference(pinnedAtEpochMillis: 200, hidden: false, openedAtEpochMillis: 200))
    try await store.deleteList(listId: id)
    #expect(try await dao.getList(listId: id) == nil)
    #expect(try await dao.getEntries(listId: id).isEmpty)
    try await store.addItems(listId: UserListIds.WantToRead, items: [listBook("a")])
    try await store.deleteList(listId: UserListIds.WantToRead)
    #expect(try await dao.getList(listId: UserListIds.WantToRead) != nil)
    #expect(try await dao.getEntries(listId: UserListIds.WantToRead).isEmpty)
  }
  @Test("Added: smart lists, finished records, preferences survive real DAO round trips")
  func records() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let store = RoomUserListStore(dao: UserListDao(database: db), now: { 500 })
    let prefs = RoomListPreferencesStore(dao: ListPreferenceDao(database: db))
    let spec = SmartListSpec(
      rules: ListRules(rules: [ListRule(field: .Pages, operator: .Under, high: 100)]), limit: 10)
    let id = try await store.createSmartList(name: " Short ", spec: spec)
    try await store.updateSmartList(listId: id, name: " New ", spec: spec, order: .Published)
    let lists = try await firstValue(store.lists)
    let smart = try #require(lists.first { $0.id == id })
    #expect(smart.name == "New" && smart.smart == spec && smart.order == .Published)
    let finished = FinishedList(
      id: id, listId: id, name: "New", startedAtEpochMillis: 1, finishedAtEpochMillis: 500,
      bookCount: 2, seriesCount: 1, readMillis: 40, itemIds: ["a", "b"])
    try await store.recordFinished(finished: finished)
    try await store.deleteList(listId: id)
    #expect(try await firstValue(store.finishedLists) == [finished])
    let choice = ListsPlaceChoice(kind: .ReadingLists, sort: .Year, view: .Rows)
    let showing = ListsShowing(
      hideOthers: [.GRIMMORY, .KAVITA], hideEmpty: [.GRIMMORY], hideCollections: true, finished: .Hide)
    try await prefs.setPlaceChoice(filter: .Server(.KAVITA), choice: choice)
    try await prefs.setShowing(showing: showing)
    let read = try await firstValue(prefs.choices)
    #expect(read.places["server:KAVITA"] == choice)
    #expect(read.placeChoice(.Server(.KAVITA)).view == .Covers)
    #expect(read.showing == showing)
    let settings = try await firstValue(
      mapListsFlow(ListPreferenceDao(database: db).observeSettings()) { $0 })
    #expect(settings.first { $0.key == "show:hideOthers" }?.value == "GRIMMORY,KAVITA")
  }
  @MainActor @Test("Added: ListsRouteState Codable snapshot round trip and back precedence")
  func snapshot() throws {
    let state = ListsRouteState(openListId: "list:1", searchQuery: "Moon", filter: .Server(.KAVITA))
    state.editDraft = testList().toDraft()
    state.smartDraft = SmartListDraft(name: "smart")
    state.selection = ["list:1"]
    state.bookSelection = ["a"]
    state.scrolled = true
    state.isImportRequested = true
    state.gridState.firstVisibleItemIndex = 8
    let data = try JSONEncoder().encode(state.save())
    let restored = ListsRouteState.restore(
      try JSONDecoder().decode(ListsRouteState.Snapshot.self, from: data))
    #expect(
      restored.openListId == "list:1" && restored.searchQuery == "Moon"
        && restored.filter == .Server(.KAVITA))
    #expect(
      !restored.isEditing && restored.selection == nil && restored.bookSelection == nil
        && !restored.scrolled && !restored.isImportRequested)
    #expect(restored.gridState.firstVisibleItemIndex == 0)
    #expect(state.back() && state.selection == nil && state.bookSelection != nil)
    #expect(state.back() && state.bookSelection == nil && state.smartDraft != nil)
    #expect(state.back() && state.smartDraft == nil && state.editDraft != nil)
    #expect(state.back() && state.editDraft == nil && state.openListId != nil)
    #expect(state.back() && state.openListId == nil && !state.scrolled)
    #expect(state.back() && !state.searching && state.filter != .All)
    #expect(state.back() && state.filter == .All)
    #expect(!state.canGoBack && !state.back())
    #expect(
      ListsRouteState.restore(.init(openListId: nil, searchQuery: nil, filterKey: "future"))
        .searchQuery == "")
    state.openList("other")
    #expect(state.openListId == "other")
  }
  @Test("Added: combine waits for every input, publishes latest values, cancels upstreams")
  func combine() async throws {
    let first = ControlledListsFlow()
    let second = ControlledListsFlow()
    let third = ControlledListsFlow()
    let received = Mutex<[[Int]]>([])
    let consumer = Task {
      for try await value in combineListsFlows([first.flow, second.flow, third.flow]) {
        received.withLock { $0.append(value) }
      }
    }
    defer { consumer.cancel() }
    for source in [first, second, third] { try await source.waitSubscribed() }
    first.emit(1)
    second.emit(2)
    try await Task.sleep(for: .milliseconds(30))
    #expect(received.withLock { $0.isEmpty })
    third.emit(3)
    try await waitUntil { received.withLock { $0.count == 1 } }
    #expect(received.withLock { $0 } == [[1, 2, 3]])
    first.emit(4)
    try await waitUntil { received.withLock { $0.count == 2 } }
    #expect(received.withLock { $0 } == [[1, 2, 3], [4, 2, 3]])
    consumer.cancel()
    do { try await consumer.value } catch is CancellationError {}
    try await waitUntil { [first, second, third].allSatisfy { $0.terminated.withLock { $0 } } }
  }
  @Test("Added: ending collection after one value stops every combine upstream")
  func combineEarlyReturn() async throws {
    let first = ControlledListsFlow()
    let second = ControlledListsFlow()
    let consumer = Task { try await firstValue(combineListsFlows([first.flow, second.flow])) }
    defer { consumer.cancel() }
    try await first.waitSubscribed()
    try await second.waitSubscribed()
    first.emit(1)
    second.emit(2)
    #expect(try await consumer.value == [1, 2])
    try await waitUntil { first.terminated.withLock { $0 } && second.terminated.withLock { $0 } }
  }
  @Test("Added: cell keys, grouping, gaps, no-match and fold contents")
  func cells() throws {
    let visible = testList("list:v", name: "Visible", entries: [entry("a", 0)])
    let hidden = testList("list:h", name: "Hidden", entries: [entry("b", 0)])
    let catalog = ListsCatalog(
      own: [visible, hidden], server: [], preferences: [hidden.id: ListPreference(hidden: true)],
      showing: ListsShowing(), progressByItemId: [:])
    let all = try buildListsCells(
      catalog: catalog, filter: .All, page: nil, underWay: nil, query: "", openFold: nil,
      columns: 1, rowColumns: 1)
    #expect(
      try all.map { try $0.cell.key } == ["places", "folder:all:list:v", "hidden"])
    #expect(all[0].top == 0 && all[0].bottom == 0)
    #expect(all[1].top > 0 && all[1].bottom == 0)
    let page = catalog.placePage(.Yours, ListsPlaceChoice(kind: .All, sort: .Name, view: .Rows))
    let folded = try buildListsCells(
      catalog: catalog, filter: .Yours, page: page, underWay: nil, query: "", openFold: .Hidden,
      columns: 1, rowColumns: 2)
    #expect(
      try folded.map { try $0.cell.key } == [
        "places", "tools", "heading:main", "folder:main:list:v", "folds",
        "rows:hidden:list:h",
      ])
    let empty = try buildListsCells(
      catalog: catalog, filter: .All, page: nil, underWay: nil, query: "xyz", openFold: nil,
      columns: 1, rowColumns: 1)
    #expect(try empty.map { try $0.cell.key } == ["places", "no-match"])
    #expect(throws: ListsError.self) {
      try ListsCell.Rows(section: "empty", lists: [], top: true, bottom: true, nextCount: 0).key
    }
    #expect(ListsPair("é", 1) != ListsPair("e\u{301}", 1))
    #expect(ListsCell.NoMatch("é") != ListsCell.NoMatch("e\u{301}"))
  }
  @Test("Added: combine ends on first upstream failure and cancels open siblings")
  func combineFailure() async throws {
    let first = ControlledListsFlow()
    let second = ControlledListsFlow()
    let ended = Mutex(false)
    let failure = Mutex<ListsError?>(nil)
    let consumer = Task {
      do { for try await _ in combineListsFlows([first.flow, second.flow]) {} } catch {
        failure.withLock { $0 = error as? ListsError }
      }
      ended.withLock { $0 = true }
    }
    defer { consumer.cancel() }
    try await first.waitSubscribed()
    try await second.waitSubscribed()
    first.fail()
    try await waitUntil { ended.withLock { $0 } && second.terminated.withLock { $0 } }
    #expect(failure.withLock { $0 } == .illegalState("upstream"))
    await consumer.value
  }
  @Test("Added: rule editor helpers, grouping, and page strings") func editor() throws {
    let time = newRule(.LastRead)
    #expect(time.low == 30 && time.unit == .Days)
    let under = ListRule(field: .Pages, operator: .Over, values: ["unused"], low: 99).withOperator(
      .Under)
    #expect(under.high == 99 && under.low == nil && under.cleaned().values.isEmpty)
    let draft = SmartListDraft(
      name: " List ", rules: ListRules(rules: [under], groups: [ListRuleGroup()]))
    #expect(draft.canSave && draft.spec.rules.groups.isEmpty)
    #expect(
      draft.rules.withRule(slot: RuleSlot(group: 0, index: nil), rule: time).groups[0].rules == [
        time
      ])
    #expect(
      ListRules(rules: [under], groups: [ListRuleGroup(rules: [time])]).pills() == [
        under.pill(), "Any of: " + time.pill(),
      ])
    #expect(
      ListRuleField.Series.plural() == "series"
        && ListRuleField.Pages.missingHint() == "Type a number.")
    #expect(LibraryTagKind.PLACE.label() == "Set in")
    let p = ItemProgressSummary(label: "", fraction: 0.25, pageCount: 10)
    #expect(try p.pageLine() == "Page 3 of 10")
    #expect(
      try ItemProgressSummary(label: "", fraction: 0, currentPage: 0, pageCount: 10).pageLine()
        == "Page 1 of 10")
    #expect(
      try UserListBook(entry: entry("missing", 0), item: nil, progress: nil).rowLine(
        showSource: true) == "Not in your library")
  }
  @Test("Added: UTF-16 keys and stable title and first-maximum ties") func strings() throws {
    let a = listBook("é")
    let b = listBook("e\u{301}")
    let lookup = try listItemsById([a, b, a.copy { $0.title = "last" }], [])
    #expect(lookup.count == 2)
    #expect(lookup.keys.map(textKey) == [textKey(a.id), textKey(b.id)])
    #expect(lookup[a.id]?.title == "last")
    let e = [entry("a", 0), entry("b", 1)].map { $0.copy { $0.primaryText = "same" } }
    #expect(sortEntries(e, .Title).map(\.itemId) == ["a", "b"])
    let cbl = CblReadingList(name: nil, books: [CblBook(series: "Same", number: "1")])
    let comics = [a, b].map {
      $0.copy { $0.comicMetadata = ComicMetadata(series: "Same", issueNumber: "1") }
    }
    #expect(textEquals(matchCbl(cbl, comics, fallbackName: "f").items[0].id, a.id))
    #expect(seriesKey("ΟΣ") == "ος")
  }
}
private func waitUntil(_ ready: @Sendable () -> Bool) async throws {
  for _ in 0..<1000 {
    if ready() { return }
    try await Task.sleep(for: .milliseconds(1))
  }
  Issue.record("Timed out waiting for flow state")
  throw ListsError.illegalState("timeout")
}
private final class ControlledListsFlow: Sendable {
  let continuation = Mutex<AsyncThrowingStream<Int, any Error>.Continuation?>(nil),
    terminated = Mutex(false)
  var flow: ModelFlow<Int> {
    ModelFlow { [self] in
      AsyncThrowingStream { c in
        c.onTermination = { [self] _ in terminated.withLock { $0 = true } }
        continuation.withLock { $0 = c }
      }
    }
  }
  func emit(_ value: Int) { continuation.withLock { $0 }?.yield(value) }
  func fail() {
    continuation.withLock { $0 }?.finish(throwing: ListsError.illegalState("upstream"))
  }
  func waitSubscribed() async throws {
    try await waitUntil { self.continuation.withLock { $0 != nil } }
  }
}
