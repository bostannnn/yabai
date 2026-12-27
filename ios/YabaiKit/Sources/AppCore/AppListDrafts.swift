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

  private func saveLocal(
    _ saved: @escaping ListCallback, _ failure: @escaping ListCallback,
    _ write: @escaping @Sendable () async throws -> String
  ) {
    writer.enqueue(on: scope) {
      do {
        let id = try await write()
        try await Self.acknowledge(id, saved)
      } catch {
        if isCancellation(error) { throw CancellationError() }
        try await MainActor.run {
          try Task.checkCancellation()
          failure(shelfChangeFailedMessage(sourceName: SourceType.LOCAL.displayName(), error: error))
        }
      }
    }
  }

  func createSmartList(
    _ name: String, spec: SmartListSpec, order: UserListOrder, onServer: SourceType?,
    onCreated: @escaping ListCallback, onFailure: @escaping ListCallback
  ) {
    guard let source = onServer else {
      saveLocal(onCreated, onFailure) { [store] in
        try await store.createSmartList(name: name, spec: spec, order: order)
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
      saveLocal(onServerSaved, onFailure) { [store] in
        try await store.updateSmartList(listId: id, name: draft.name, spec: draft.spec, order: draft.order)
        return id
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

  func applyDraft(
    _ draft: UserListDraft, onServerSaved: @escaping ListCallback, onFailure: @escaping ListCallback,
    onMirrorFailure: ListCallback? = nil
  ) {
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
    saveLocal({ savedId in
      onServerSaved(savedId)
      guard let want = lists.first(where: { textEquals($0.id, id) && $0.kind == .WantToRead }) else { return }
      let removed = draft.removedItemIds.compactMap { catalog[$0] }
      if !removed.isEmpty {
        servers.mirrorWantToRead(want, removed, catalog: catalog, added: false, onMirrorFailure ?? onFailure)
      }
    }, onFailure) { [store] in
      try await store.updateDetails(listId: id, name: draft.name, description: draft.description)
      try await store.setOrder(listId: id, order: draft.order)
      if !draft.removedItemIds.isEmpty {
        try await store.removeItems(listId: id, itemIds: Array(draft.removedItemIds))
      }
      try await store.reorder(listId: id, orderedItemIds: draft.itemIds)
      return id
    }
  }

  private nonisolated static func saveOrder(_ draft: UserListDraft, _ server: any ServerShelfStore) async throws {
    if draft.isServerShelf { try await server.setOrder(listId: draft.listId, order: draft.order) }
    else { try await server.reorder(listId: draft.listId, orderedItemIds: draft.itemIds) }
  }

  func changeBooks(
    change: ListBookChange, onFailure: @escaping ListCallback
  ) -> @MainActor @Sendable () -> Void {
    let list = change.list
    if change.before.isOnServer {
      guard let shelf = shelf(list.id), let server = servers.serverLists.forKind(shelf.sourceType, shelf.kind) else {
        onFailure(shelf(list.id) == nil ? "This list is unavailable" : "Server unavailable")
        return {}
      }
      applyDraft(change.after, onServerSaved: { _ in }, onFailure: onFailure)
      return { [servers, originalIds = shelf.itemIds] in
        servers.changeServer(server, onFailure) {
          try await change.undo(store: server, originalIds: originalIds)
        }
      }
    }
    let mirrored = list.kind == .WantToRead ? change.removed.compactMap { catalog[$0.itemId] } : []
    applyDraft(change.after, onServerSaved: { _ in }, onFailure: onFailure)
    return { [writer, scope, store, servers, catalog] in
      writer.enqueue(on: scope) {
        try await change.undo(store: store)
        // Queue the add after the removal even when Undo was tapped during the save.
        if !mirrored.isEmpty {
          try await MainActor.run {
            try Task.checkCancellation()
            servers.mirrorWantToRead(list, mirrored, catalog: catalog, added: true, onFailure)
          }
        }
      }
    }
  }
}
