import CoreCommon
import CoreModel
import FeatureLists

/// A short-lived snapshot at the tap, before any store suspends.
@MainActor struct AppListDrafts {
  let store: any UserListStore
  let writer: SerialWriter
  let scope: TaskScope
  let servers: AppServerLists
  let shelves: [ServerShelf]?
  let lists: [UserList]
  let catalog: ModelStringMap<ReadableItem>

  init(_ owner: AppListsViewModel) {
    store = owner.store
    writer = owner.writer
    scope = owner.scope
    servers = owner.servers
    shelves = owner.shelves
    lists = owner.lists
    catalog = owner.catalog
  }

  static func acknowledge(_ id: String, _ callback: ListCallback) throws {
    try Task.checkCancellation()
    callback(id)
  }

  func createList(_ name: String, items: [ReadableItem], onCreated: @escaping ListCallback) {
    writer.enqueue(on: scope) { [store] in
      let id = try await store.createList(name: name, items: items)
      try await Self.acknowledge(id, onCreated)
    }
  }

  func createSmartList(
    _ name: String, spec: SmartListSpec, order: UserListOrder, onServer: SourceType?,
    onCreated: @escaping ListCallback, onFailure: @escaping ListCallback
  ) {
    guard let source = onServer else {
      writer.enqueue(on: scope) { [store] in
        let id = try await store.createSmartList(name: name, spec: spec, order: order)
        try await Self.acknowledge(id, onCreated)
      }
      return
    }
    guard let server = servers.serverLists.forKind(source, .ServerMagicShelf) else { return onFailure("Server unavailable") }
    servers.changeServer(server, onFailure) {
      let id = try await server.createRuled(name: name, rules: spec.rules)
      try await server.setOrder(listId: id, order: order)
      try await Self.acknowledge(id, onCreated)
    }
  }

  private func shelf(_ id: String) -> ServerShelf? { shelves?.first { textEquals($0.id, id) } }

  func saveSmartDraft(
    _ draft: SmartListDraft, onCreated: @escaping ListCallback, onServerSaved: @escaping ListCallback,
    onFailure: @escaping ListCallback
  ) {
    guard let id = draft.listId else {
      createSmartList(draft.name, spec: draft.spec, order: draft.order, onServer: draft.onServer,
                      onCreated: onCreated, onFailure: onFailure)
      return
    }
    guard let shelf = shelf(id) else {
      guard draft.onServer == nil else { return onFailure("This magic shelf is unavailable") }
      writer.enqueue(on: scope) { [store] in
        try await store.updateSmartList(listId: id, name: draft.name, spec: draft.spec, order: draft.order)
      }
      return
    }
    guard let server = servers.serverLists.forKind(shelf.sourceType, shelf.kind) else { return onFailure("Server unavailable") }
    servers.changeServer(server, onFailure) {
      try await server.setOrder(listId: id, order: draft.order)
      try await server.updateRuled(listId: id, name: draft.name, rules: draft.savedRules)
      try await Self.acknowledge(id, onServerSaved)
    }
  }

  func applyDraft(_ draft: UserListDraft, onServerSaved: @escaping ListCallback, onFailure: @escaping ListCallback) {
    let id = draft.listId
    if draft.isOnServer {
      guard let shelf = shelf(id) else { return onFailure("This list is unavailable") }
      guard let server = servers.serverLists.forKind(shelf.sourceType, shelf.kind) else { return onFailure("Server unavailable") }
      servers.changeServer(server, onFailure) {
        try await server.rename(listId: id, name: draft.name)
        try await server.removeFromShelf(listId: id, itemIds: Array(draft.removedItemIds))
        try await Self.saveOrder(draft, server)
        try await Self.acknowledge(id, onServerSaved)
      }
      return
    }
    writer.enqueue(on: scope) { [store] in
      try await store.updateDetails(listId: id, name: draft.name, description: draft.description)
      try await store.setOrder(listId: id, order: draft.order)
      if !draft.removedItemIds.isEmpty {
        try await store.removeItems(listId: id, itemIds: Array(draft.removedItemIds))
      }
      try await store.reorder(listId: id, orderedItemIds: draft.itemIds)
    }
    if let want = lists.first(where: { textEquals($0.id, id) && $0.kind == .WantToRead }) {
      let removed = draft.removedItemIds.compactMap { catalog[$0] }
      if !removed.isEmpty { servers.mirrorWantToRead(want, removed, catalog: catalog, added: false, onFailure) }
    }
  }

  private nonisolated static func saveOrder(_ draft: UserListDraft, _ server: any ServerShelfStore) async throws {
    if draft.isServerShelf { try await server.setOrder(listId: draft.listId, order: draft.order) }
    else { try await server.reorder(listId: draft.listId, orderedItemIds: draft.itemIds) }
  }

  func restoreDraft(
    _ list: UserList, before: UserListDraft, readded: [ReadableItem], onFailure: @escaping ListCallback
  ) {
    if let server = servers.serverLists.forList(list) {
      servers.changeServer(server, onFailure) {
        if !readded.isEmpty { try await server.setInShelf(listId: list.id, items: readded, inShelf: true) }
        try await Self.saveOrder(before, server)
      }
      return
    }
    writer.enqueue(on: scope) { [store] in
      if !readded.isEmpty { try await store.addItems(listId: list.id, items: readded) }
      try await store.setOrder(listId: before.listId, order: before.order)
      try await store.reorder(listId: before.listId, orderedItemIds: before.itemIds)
    }
    if list.kind == .WantToRead && !readded.isEmpty { servers.mirrorWantToRead(list, readded, catalog: catalog, added: true, onFailure) }
  }
}
