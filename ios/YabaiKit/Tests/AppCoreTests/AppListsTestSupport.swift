import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import FeatureLists
import FeatureSettings
import Foundation
import Testing
import YabaiUI

func listIssue(_ number: Int, local: Bool = false) -> ReadableItem {
  let id = local ? "local:akira-\(number).cbz" : "kavita:item:\(number)"
  return ReadableItem(
    id: id, sourceType: local ? .LOCAL : .KAVITA, libraryId: local ? "local" : "kavita:library:1",
    remoteId: local ? nil : id, isLocalImport: local, remoteFileType: local ? nil : "series-7",
    title: "Akira \(number)", format: .CBZ, comicMetadata: .init(series: "Akira", issueNumber: String(number)))
}

final class ListsTestServer: ServerShelfStore {
  let sourceType: SourceType
  let kind: UserListKind
  let shelf: ServerShelf
  let calls = CurrentValueFlow<[String]>([])
  let saved = CurrentValueFlow<ListRules?>(nil)
  let failure = CurrentValueFlow<Int>(0)
  var shelves: ModelFlow<[ServerShelf]> { CurrentValueFlow([shelf]).flow }

  init(_ source: SourceType, _ kind: UserListKind, _ id: String, _ name: String, _ items: [String]) {
    sourceType = source
    self.kind = kind
    let reading = kind == .ServerReadingList
    shelf = ServerShelf(
      id: serverListId(source, kind, id), sourceType: source, remote: .init(remoteId: id, name: name),
      order: reading ? .Custom : .Title, hideFinished: false, itemIds: items, isOrdered: reading, kind: kind)
  }

  func record(_ call: String) { calls.update { $0.append(call) } }
  func refresh(force: Bool) async throws { record("refresh") }
  func refreshList(listId: String, force: Bool) async throws { record("page") }
  func createShelf(name: String, items: [ReadableItem]) async throws -> String { record(name); return shelf.id }
  func createRuled(name: String, rules: ListRules) async throws -> String {
    saved.set(rules)
    record("create \(name)")
    return shelf.id
  }
  func updateRuled(listId: String, name: String, rules: ListRules) async throws { saved.set(rules); record("rules") }
  func rename(listId: String, name: String) async throws { record("rename") }
  func delete(listId: String) async throws { record("delete") }
  func setInShelf(listId: String, items: [ReadableItem], inShelf: Bool) async throws {
    record("membership")
    switch failure.value {
    case 1: throw ListsError.illegalState("Read only")
    case 2: throw URLError(.cancelled)
    case 3: throw CancellationError()
    case 4: throw URLError(.notConnectedToInternet)
    default: break
    }
  }
  let removalGate = CurrentValueFlow<Bool>(false)
  func removeFromShelf(listId: String, itemIds: [String]) async throws {
    record("remove")
    for try await blocked in removalGate {
      try Task.checkCancellation()
      if !blocked { break }
    }
  }
  func reorder(listId: String, orderedItemIds: [String]) async throws { record("reorder") }
  func setOrder(listId: String, order: UserListOrder) async throws { record(order.rawValue) }
  func setHideFinished(listId: String, hideFinished: Bool) async throws { record("hide") }
}

final class ListsTestMirror: ServerWantToRead {
  let sourceType = SourceType.KAVITA
  let removed = CurrentValueFlow<[ModelStringSet]>([])
  let changes = CurrentValueFlow<[String]>([])
  let fails = CurrentValueFlow(false)
  let failureGate = ReaderTestGate()
  func seriesIdOf(_ item: ReadableItem) -> String? { item.remoteFileType }
  func add(seriesIds: ModelStringSet) async throws { changes.update { $0.append("add") } }
  func remove(seriesIds: ModelStringSet) async throws {
    changes.update { $0.append("remove") }
    removed.update { $0.append(seriesIds) }
    if fails.value {
      try await failureGate.wait()
      throw ListsError.illegalState("Offline")
    }
  }
}

final class ListsTestPreferences: ListPreferencesStore {
  let calls = CurrentValueFlow<[String]>([])
  var preferences: ModelFlow<ModelStringMap<ListPreference>> {
    CurrentValueFlow<ModelStringMap<ListPreference>>(["pinned": .init(pinnedAtEpochMillis: 10)]).flow
  }
  var choices: ModelFlow<ListsChoices> { CurrentValueFlow(ListsChoices(showing: .init(hideCollections: true))).flow }
  func setPinned(listIds: [String], pinned: Bool) async throws {
    try await Task.sleep(for: .milliseconds(5))
    calls.update { $0.append("pin \(listIds.joined()) \(pinned)") }
  }
  func setHidden(listIds: [String], hidden: Bool) async throws {
    calls.update { $0.append("hide \(listIds.joined()) \(hidden)") }
  }
  func markOpened(listId: String) async throws { calls.update { $0.append("open \(listId)") } }
  func setPlaceChoice(filter: ListsFilter, choice: ListsPlaceChoice) async throws {}
  func setShowing(showing: ListsShowing) async throws {}
}

@MainActor final class ListsHarness: ListLibraryActions {
  let scope = TaskScope()
  let observers = TaskScope()
  let reading = ListsTestServer(.KAVITA, .ServerReadingList, "8", "Akira", [listIssue(1).id, listIssue(2).id])
  let magic = ListsTestServer(.GRIMMORY, .ServerMagicShelf, "9", "Reading", ["grimmory:item:3"])
  let shelf = ListsTestServer(.GRIMMORY, .ServerShelf, "10", "Favourites", ["grimmory:item:3"])
  let mirror = ListsTestMirror()
  let prefs = ListsTestPreferences()
  let store: RoomUserListStore<UserListDao>
  let dao: UserListDao
  let model: AppListsViewModel
  var uiState = AppUiState(
    items: [listIssue(1), listIssue(2), listIssue(3, local: true),
            ReadableItem(id: "grimmory:item:3", sourceType: .GRIMMORY, libraryId: "g", title: "Dune", format: .EPUB)],
    connections: [.GRIMMORY: RemoteSourceConnectionUiState(source: .GRIMMORY, hasStoredSession: true),
                  .KAVITA: RemoteSourceConnectionUiState(source: .KAVITA, hasStoredSession: true)])
  var events: [String] = []
  var messages: [AppToastMessage] = []
  var toast: ListsToast { { [weak self] in self?.messages.append($0) } }
  var modes: AppListLibraryModes { AppListLibraryModes(app: self, model: model, onFailure: shelfFailureToast(toast)) }

  init() throws {
    dao = UserListDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    store = RoomUserListStore(dao: dao)
    model = AppListsViewModel(
      store: store, serverLists: provideServerListStores(sources: [.GRIMMORY: [magic, shelf], .KAVITA: [reading]]),
      serverWantToRead: mirror, listPreferences: prefs, scope: scope)
  }

  func observe() async throws {
    observers.launch { [model] in await model.observeLists() }
    try await pendingUntil {
      !self.model.lists.isEmpty && self.model.shelves != nil && self.model.finishedLists != nil
        && self.model.choices.showing.hideCollections && !self.model.preferences.isEmpty
    }
  }
  func stop() { observers.cancel(); scope.cancel() }
  func onLibraryFiltersChanged(_ filters: LibraryFilterState, source: SourceType, persist: Bool) {
    events.append("filters \(persist)")
    uiState.libraryFiltersBySource[source] = filters
  }
  func openLibrarySource(_ source: SourceType) {
    events.append("library")
    uiState.selectedSource = source
  }
  func onTopLevelSelected(_ destination: TopLevelDestination) { events.append(destination.rawValue) }
}
