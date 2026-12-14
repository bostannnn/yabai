import CoreCommon
import CoreModel
import FeatureLists
import Observation

public func provideServerListStores(sources: [SourceType: [any ServerShelfStore]]) -> ServerListStores {
  ServerListStores(all: SourceType.allCases.flatMap { sources[$0] ?? [] })
}

public typealias ListCallback = @MainActor @Sendable (String) -> Void

@MainActor @Observable public final class AppListsViewModel {
  public let routeState: ListsRouteState
  private var lookup = ListsItemLookup([:])
  public var catalog: ModelStringMap<ReadableItem> {
    get { lookup.itemsById }
    set { useCatalog(ListsItemLookup(newValue)) }
  }
  func useCatalog(_ next: ListsItemLookup) {
    if lookup !== next { lookup = next }
  }
  public internal(set) var catalogData: ListsCatalogData?
  @ObservationIgnored var keepDownloadedAsked: ModelStringSet = []

  public private(set) var lists: [UserList] = []
  public private(set) var shelves: [ServerShelf]?
  public private(set) var preferences: ModelStringMap<ListPreference> = [:]
  public private(set) var choices = ListsChoices()
  public private(set) var finishedLists: [FinishedList]?

  let store: any UserListStore
  let servers: AppServerLists
  var serverLists: ServerListStores { servers.serverLists }
  private let listPreferences: any ListPreferencesStore
  let scope: TaskScope
  let writer = SerialWriter()

  public init(
    store: any UserListStore, serverLists: ServerListStores, serverWantToRead: any ServerWantToRead,
    listPreferences: any ListPreferencesStore, scope: TaskScope, routeState: ListsRouteState = ListsRouteState()
  ) {
    self.store = store
    servers = AppServerLists(serverLists, mirror: serverWantToRead, scope: scope)
    self.listPreferences = listPreferences
    self.scope = scope
    self.routeState = routeState
  }

  /// Run once on the owner's scope. Each Room observation has an independent lifetime.
  public func observeLists() async {
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await collectLists(self.store.lists) { self.lists = $0 } }
      group.addTask { await collectLists(self.serverLists.lists) { self.shelves = $0 } }
      group.addTask { await collectLists(self.listPreferences.preferences) { self.preferences = $0 } }
      group.addTask { await collectLists(self.listPreferences.choices) { self.choices = $0 } }
      group.addTask { await collectLists(self.store.finishedLists) { self.finishedLists = $0 } }
    }
  }

  public func setPinned(_ listIds: [String], pinned: Bool) {
    writer.enqueue(on: scope) { [listPreferences] in
      try await listPreferences.setPinned(listIds: listIds, pinned: pinned)
    }
  }
  public func setHidden(_ listIds: [String], hidden: Bool) {
    writer.enqueue(on: scope) { [listPreferences] in
      try await listPreferences.setHidden(listIds: listIds, hidden: hidden)
    }
  }
  public func markPageOpened(_ id: String) {
    writer.enqueue(on: scope) { [listPreferences] in try await listPreferences.markOpened(listId: id) }
  }
  public func setPlaceChoice(_ filter: ListsFilter, _ choice: ListsPlaceChoice) {
    writer.enqueue(on: scope) { [listPreferences] in
      try await listPreferences.setPlaceChoice(filter: filter, choice: choice)
    }
  }
  public func setShowing(_ showing: ListsShowing) {
    writer.enqueue(on: scope) { [listPreferences] in try await listPreferences.setShowing(showing: showing) }
  }
  public func recordFinished(_ finished: FinishedList) {
    writer.enqueue(on: scope) { [store] in try await store.recordFinished(finished: finished) }
  }
  public func markOpened(_ id: String) {
    writer.enqueue(on: scope) { [store] in try await store.markOpened(listId: id) }
  }
  public func setKeepNextDownloaded(_ list: UserList, keep: Bool) {
    writer.enqueue(on: scope) { [store] in try await store.setKeepNextDownloaded(listId: list.id, keep: keep) }
  }
  public func setOrder(_ list: UserList, order: UserListOrder) {
    if let server = serverLists.forList(list) {
      servers.writer(for: server).enqueue(on: scope) { try await server.setOrder(listId: list.id, order: order) }
    } else {
      writer.enqueue(on: scope) { [store] in try await store.setOrder(listId: list.id, order: order) }
    }
  }
  public func setHideFinished(_ list: UserList, hideFinished: Bool) {
    if let server = serverLists.forList(list) {
      servers.writer(for: server).enqueue(on: scope) { try await server.setHideFinished(listId: list.id, hideFinished: hideFinished) }
    } else {
      writer.enqueue(on: scope) { [store] in try await store.setHideFinished(listId: list.id, hideFinished: hideFinished) }
    }
  }

  public func refreshShelves() { servers.refreshShelves() }
  public func refreshList(_ list: UserList) { servers.refreshList(list) }
  public func keepsRuledLists(_ source: SourceType) -> Bool {
    serverLists.forKind(source, .ServerMagicShelf) != nil
  }

  public func createServerList(
    _ source: SourceType, name: String, items: [ReadableItem],
    onCreated: @escaping ListCallback = { _ in }, onFailure: @escaping ListCallback = { _ in }
  ) {
    servers.createServerList(source, name: name, items: items, onCreated: onCreated, onFailure: onFailure)
  }

  public func setInList(
    _ list: UserList, items: [ReadableItem], inList: Bool, onFailure: @escaping ListCallback = { _ in }
  ) {
    if let server = serverLists.forList(list) {
      servers.changeServer(server, onFailure) { try await server.setInShelf(listId: list.id, items: items, inShelf: inList) }
      return
    }
    writer.enqueue(on: scope) { [store] in
      if inList { try await store.addItems(listId: list.id, items: items) }
      else { try await store.removeItems(listId: list.id, itemIds: items.map(\.id)) }
    }
    if list.kind == .WantToRead { servers.mirrorWantToRead(list, items, catalog: catalog, added: inList, onFailure) }
  }

  public func deleteList(_ list: UserList, onFailure: @escaping ListCallback = { _ in }) {
    if let server = serverLists.forList(list) {
      servers.changeServer(server, onFailure) { try await server.delete(listId: list.id) }
    } else {
      writer.enqueue(on: scope) { [store] in try await store.deleteList(listId: list.id) }
    }
  }

  public func createList(_ name: String, items: [ReadableItem], onCreated: @escaping ListCallback = { _ in }) {
    AppListDrafts(self).createList(name, items: items, onCreated: onCreated)
  }

  public func createSmartList(
    _ name: String, spec: SmartListSpec, order: UserListOrder, onServer: SourceType? = nil,
    onCreated: @escaping ListCallback = { _ in }, onFailure: @escaping ListCallback = { _ in }
  ) {
    AppListDrafts(self).createSmartList(name, spec: spec, order: order, onServer: onServer,
                                        onCreated: onCreated, onFailure: onFailure)
  }

  public func saveSmartDraft(
    _ draft: SmartListDraft, onCreated: @escaping ListCallback = { _ in },
    onServerSaved: @escaping ListCallback = { _ in }, onFailure: @escaping ListCallback = { _ in }
  ) {
    AppListDrafts(self).saveSmartDraft(
      draft, onCreated: onCreated, onServerSaved: onServerSaved, onFailure: onFailure)
  }

  public func applyDraft(
    _ draft: UserListDraft, onServerSaved: @escaping ListCallback = { _ in },
    onFailure: @escaping ListCallback = { _ in }
  ) {
    AppListDrafts(self).applyDraft(draft, onServerSaved: onServerSaved, onFailure: onFailure)
  }

  public func restoreDraft(
    _ list: UserList, before: UserListDraft, readded: [ReadableItem], onFailure: @escaping ListCallback = { _ in }
  ) {
    AppListDrafts(self).restoreDraft(list, before: before, readded: readded, onFailure: onFailure)
  }
}

@MainActor private func collectLists<T: Sendable & Equatable>(_ flow: ModelFlow<T>, publish: @MainActor (T) -> Void) async {
  do {
    var last: T?
    for try await value in flow {
      try Task.checkCancellation()
      if last != value { publish(value); last = value }
    }
  } catch {
    // End just this child on cancellation or observation failure, retaining the last value.
    return
  }
}
