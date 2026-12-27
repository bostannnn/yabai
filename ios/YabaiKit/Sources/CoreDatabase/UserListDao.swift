import CoreModel
import GRDB

public struct UserListDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func observeLists() -> AsyncValueObservation<[UserListEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM user_lists")
    return observeQuery(database: database, tables: ["user_lists"]) { db in
      try UserListEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func observeEntries() -> AsyncValueObservation<[UserListEntryEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM user_list_entries ORDER BY listId, position")
    return observeQuery(database: database, tables: ["user_list_entries"]) { db in
      try UserListEntryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getList(listId: String) async throws -> UserListEntity? {
    try await database.read { db in try Self.getList(db, listId: listId) }
  }
  static func getList(_ db: Database, listId: String) throws -> UserListEntity? {
    let query = DatabaseQuery(
      sql: "SELECT * FROM user_lists WHERE id = :listId",
      bindings: ["listId": .value(listId.databaseValue)])
    return try UserListEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func getEntries(listId: String) async throws -> [UserListEntryEntity] {
    try await database.read { db in try Self.getEntries(db, listId: listId) }
  }
  static func getEntries(_ db: Database, listId: String) throws -> [UserListEntryEntity] {
    let query = DatabaseQuery(
      sql: "SELECT * FROM user_list_entries WHERE listId = :listId ORDER BY position",
      bindings: ["listId": .value(listId.databaseValue)])
    return try UserListEntryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func upsertList(list: UserListEntity) async throws {
    try await database.write { db in try Self.upsertList(db, list: list) }
  }
  static func upsertList(_ db: Database, list: UserListEntity) throws {
    try list.insert(db, onConflict: .replace)
  }

  public func insertListIfMissing(list: UserListEntity) async throws {
    try await database.write { db in try Self.insertListIfMissing(db, list: list) }
  }
  static func insertListIfMissing(_ db: Database, list: UserListEntity) throws {
    try list.insert(db, onConflict: .ignore)
  }

  public func upsertEntries(entries: [UserListEntryEntity]) async throws {
    try await database.write { db in try Self.upsertEntries(db, entries: entries) }
  }
  static func upsertEntries(_ db: Database, entries: [UserListEntryEntity]) throws {
    for record in entries { try record.insert(db, onConflict: .replace) }
  }

  public func deleteEntries(listId: String, itemIds: [String]) async throws {
    try await database.write { db in try Self.deleteEntries(db, listId: listId, itemIds: itemIds) }
  }
  static func deleteEntries(_ db: Database, listId: String, itemIds: [String]) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM user_list_entries WHERE listId = :listId AND itemId IN (:itemIds)",
      bindings: [
        "listId": .value(listId.databaseValue), "itemIds": .list(itemIds.map { $0.databaseValue }),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteAllEntries(listId: String) async throws {
    try await database.write { db in try Self.deleteAllEntries(db, listId: listId) }
  }
  static func deleteAllEntries(_ db: Database, listId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM user_list_entries WHERE listId = :listId",
      bindings: ["listId": .value(listId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteListRow(listId: String) async throws {
    try await database.write { db in try Self.deleteListRow(db, listId: listId) }
  }
  static func deleteListRow(_ db: Database, listId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM user_lists WHERE id = :listId",
      bindings: ["listId": .value(listId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func markOpened(listId: String, atEpochMillis: Int64) async throws {
    try await database.write { db in
      try Self.markOpened(db, listId: listId, atEpochMillis: atEpochMillis)
    }
  }
  static func markOpened(_ db: Database, listId: String, atEpochMillis: Int64) throws {
    let query = DatabaseQuery(
      sql: "UPDATE user_lists SET lastOpenedAtEpochMillis = :atEpochMillis WHERE id = :listId",
      bindings: [
        "listId": .value(listId.databaseValue),
        "atEpochMillis": .value(atEpochMillis.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func observeFinishedLists() -> AsyncValueObservation<[FinishedListEntity]> {
    let query = DatabaseQuery(
      sql: "SELECT * FROM finished_lists ORDER BY finishedAtEpochMillis DESC")
    return observeQuery(database: database, tables: ["finished_lists"]) { db in
      try FinishedListEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func insertFinishedList(finished: FinishedListEntity) async throws {
    try await database.write { db in try Self.insertFinishedList(db, finished: finished) }
  }
  static func insertFinishedList(_ db: Database, finished: FinishedListEntity) throws {
    try finished.insert(db, onConflict: .replace)
  }

  public func deleteFinishedList(id: String) async throws {
    try await database.write { db in try Self.deleteFinishedList(db, id: id) }
  }
  static func deleteFinishedList(_ db: Database, id: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM finished_lists WHERE id = :id", bindings: ["id": .value(id.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }
}

extension UserListDao {
  public func deleteList(listId: String) async throws {
    try await database.write { db in
      try Self.deleteAllEntries(db, listId: listId)
      try Self.deleteListRow(db, listId: listId)
    }
  }

  public func reorder(listId: String, orderedItemIds: [String], atEpochMillis: Int64) async throws {
    try await database.write { db in
      let entries = try Self.getEntries(db, listId: listId)
      let byId = ModelStringMap(entries.map { ($0.itemId, $0) })
      let named = orderedItemIds.compactMap { byId[$0] }
      let ids = ModelStringSet(orderedItemIds)
      let rest = entries.filter { !ids.contains($0.itemId) }
      try Self.upsertEntries(
        db,
        entries: (named + rest).enumerated().map { index, entry in
          entry.copy { $0.position = index }
        })
      if var list = try Self.getList(db, listId: listId) {
        list.updatedAtEpochMillis = atEpochMillis
        try Self.upsertList(db, list: list)
      }
    }
  }

  public func restoreEntries(
    listId: String, removed: [UserListEntryEntity], positions: ModelStringMap<Int>, atEpochMillis: Int64
  ) async throws {
    try await database.write { db in
      guard var list = try Self.getList(db, listId: listId) else { return }
      var next = Int32(truncatingIfNeeded: positions.values.max() ?? -1) &+ 1
      let restored = try Self.getEntries(db, listId: listId).map { entry in
        if let position = positions[entry.itemId] { return entry.copy { $0.position = position } }
        defer { next &+= 1 }
        return entry.copy { $0.position = Int(next) }
      }
      try Self.upsertEntries(db, entries: restored + removed)
      list.updatedAtEpochMillis = atEpochMillis
      try Self.upsertList(db, list: list)
    }
  }

  public func addEntries(listId: String, entries: [UserListEntryEntity], atEpochMillis: Int64)
    async throws
  {
    try await database.write { db in
      let existing = try Self.getEntries(db, listId: listId)
      let ids = ModelStringSet(existing.map(\.itemId))
      var next = Int32(truncatingIfNeeded: existing.map(\.position).max() ?? -1) &+ 1
      let added = distinctBy(entries.filter { !ids.contains($0.itemId) }) { textKey($0.itemId) }.map
      { entry in
        defer { next = next &+ 1 }
        return entry.copy {
          $0.listId = listId
          $0.position = Int(next)
        }
      }
      guard !added.isEmpty else { return }
      try Self.upsertEntries(db, entries: added)
      if var list = try Self.getList(db, listId: listId) {
        list.updatedAtEpochMillis = atEpochMillis
        try Self.upsertList(db, list: list)
      }
    }
  }
}
