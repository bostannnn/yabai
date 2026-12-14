import CoreModel
import GRDB

public struct ServerListDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func observeLists() -> AsyncValueObservation<[ServerListEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM server_lists")
    return observeQuery(database: database, tables: ["server_lists"]) { db in
      try ServerListEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func observeItems() -> AsyncValueObservation<[ServerListItemEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM server_list_items ORDER BY listId, position")
    return observeQuery(database: database, tables: ["server_list_items"]) { db in
      try ServerListItemEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getList(listId: String) async throws -> ServerListEntity? {
    try await database.read { db in try Self.getList(db, listId: listId) }
  }
  static func getList(_ db: Database, listId: String) throws -> ServerListEntity? {
    let query = DatabaseQuery(
      sql: "SELECT * FROM server_lists WHERE id = :listId",
      bindings: ["listId": .value(listId.databaseValue)])
    return try ServerListEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func getLists(sourceType: String) async throws -> [ServerListEntity] {
    try await database.read { db in try Self.getLists(db, sourceType: sourceType) }
  }
  static func getLists(_ db: Database, sourceType: String) throws -> [ServerListEntity] {
    let query = DatabaseQuery(
      sql: "SELECT * FROM server_lists WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try ServerListEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getLists(sourceType: String, kind: String) async throws -> [ServerListEntity] {
    try await database.read { db in try Self.getLists(db, sourceType: sourceType, kind: kind) }
  }
  static func getLists(_ db: Database, sourceType: String, kind: String) throws
    -> [ServerListEntity]
  {
    let query = DatabaseQuery(
      sql: "SELECT * FROM server_lists WHERE sourceType = :sourceType AND kind = :kind",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "kind": .value(kind.databaseValue),
      ])
    return try ServerListEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getItems(listId: String) async throws -> [ServerListItemEntity] {
    try await database.read { db in try Self.getItems(db, listId: listId) }
  }
  static func getItems(_ db: Database, listId: String) throws -> [ServerListItemEntity] {
    let query = DatabaseQuery(
      sql: "SELECT * FROM server_list_items WHERE listId = :listId ORDER BY position",
      bindings: ["listId": .value(listId.databaseValue)])
    return try ServerListItemEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func upsertList(list: ServerListEntity) async throws {
    try await database.write { db in try Self.upsertList(db, list: list) }
  }
  static func upsertList(_ db: Database, list: ServerListEntity) throws {
    try list.insert(db, onConflict: .replace)
  }

  public func upsertLists(lists: [ServerListEntity]) async throws {
    try await database.write { db in try Self.upsertLists(db, lists: lists) }
  }
  static func upsertLists(_ db: Database, lists: [ServerListEntity]) throws {
    for record in lists { try record.insert(db, onConflict: .replace) }
  }

  public func upsertItems(items: [ServerListItemEntity]) async throws {
    try await database.write { db in try Self.upsertItems(db, items: items) }
  }
  static func upsertItems(_ db: Database, items: [ServerListItemEntity]) throws {
    for record in items { try record.insert(db, onConflict: .replace) }
  }

  public func deleteItems(listId: String, itemIds: [String]) async throws {
    try await database.write { db in try Self.deleteItems(db, listId: listId, itemIds: itemIds) }
  }
  static func deleteItems(_ db: Database, listId: String, itemIds: [String]) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM server_list_items WHERE listId = :listId AND itemId IN (:itemIds)",
      bindings: [
        "listId": .value(listId.databaseValue), "itemIds": .list(itemIds.map { $0.databaseValue }),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteAllItems(listId: String) async throws {
    try await database.write { db in try Self.deleteAllItems(db, listId: listId) }
  }
  static func deleteAllItems(_ db: Database, listId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM server_list_items WHERE listId = :listId",
      bindings: ["listId": .value(listId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteItemsOfSource(sourceType: String) async throws {
    try await database.write { db in try Self.deleteItemsOfSource(db, sourceType: sourceType) }
  }
  static func deleteItemsOfSource(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM server_list_items WHERE listId IN (SELECT id FROM server_lists WHERE sourceType = :sourceType)",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteListsOfSource(sourceType: String) async throws {
    try await database.write { db in try Self.deleteListsOfSource(db, sourceType: sourceType) }
  }
  static func deleteListsOfSource(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM server_lists WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteItemsOfKind(sourceType: String, kind: String) async throws {
    try await database.write { db in
      try Self.deleteItemsOfKind(db, sourceType: sourceType, kind: kind)
    }
  }
  static func deleteItemsOfKind(_ db: Database, sourceType: String, kind: String) throws {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM server_list_items WHERE listId IN (SELECT id FROM server_lists WHERE sourceType = :sourceType AND kind = :kind)",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "kind": .value(kind.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteListsOfKind(sourceType: String, kind: String) async throws {
    try await database.write { db in
      try Self.deleteListsOfKind(db, sourceType: sourceType, kind: kind)
    }
  }
  static func deleteListsOfKind(_ db: Database, sourceType: String, kind: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM server_lists WHERE sourceType = :sourceType AND kind = :kind",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "kind": .value(kind.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteListRow(listId: String) async throws {
    try await database.write { db in try Self.deleteListRow(db, listId: listId) }
  }
  static func deleteListRow(_ db: Database, listId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM server_lists WHERE id = :listId",
      bindings: ["listId": .value(listId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }
}

extension ServerListDao {
  public func deleteList(listId: String) async throws {
    try await database.write { db in
      try Self.deleteAllItems(db, listId: listId)
      try Self.deleteListRow(db, listId: listId)
    }
  }
  public func replaceSource(
    sourceType: String, lists: [ServerListEntity], items: [ServerListItemEntity]
  ) async throws {
    try await database.write { db in
      try Self.deleteItemsOfSource(db, sourceType: sourceType)
      try Self.deleteListsOfSource(db, sourceType: sourceType)
      try Self.upsertLists(db, lists: lists)
      try Self.upsertItems(db, items: items)
    }
  }
  public func replaceKind(
    sourceType: String, kind: String, lists: [ServerListEntity], items: [ServerListItemEntity]
  ) async throws {
    try await database.write { db in
      try Self.deleteItemsOfKind(db, sourceType: sourceType, kind: kind)
      try Self.deleteListsOfKind(db, sourceType: sourceType, kind: kind)
      try Self.upsertLists(db, lists: lists)
      try Self.upsertItems(db, items: items)
    }
  }
  public func replaceItems(listId: String, itemIds: [String]) async throws {
    try await database.write { db in
      try Self.deleteAllItems(db, listId: listId)
      try Self.upsertItems(
        db,
        items: itemIds.enumerated().map {
          ServerListItemEntity(listId: listId, itemId: $0.element, position: $0.offset)
        })
    }
  }
  public func addItems(listId: String, itemIds: [String]) async throws {
    try await database.write { db in
      let existing = try Self.getItems(db, listId: listId)
      let ids = ModelStringSet(existing.map(\.itemId))
      var next = Int32(truncatingIfNeeded: existing.map(\.position).max() ?? -1) &+ 1
      let added = distinctText(itemIds).filter { !ids.contains($0) }.map { id in
        defer { next = next &+ 1 }
        return ServerListItemEntity(listId: listId, itemId: id, position: Int(next))
      }
      if !added.isEmpty { try Self.upsertItems(db, items: added) }
    }
  }
}
