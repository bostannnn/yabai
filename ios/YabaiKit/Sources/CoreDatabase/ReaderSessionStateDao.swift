import CoreModel
import GRDB

public struct ReaderSessionStateDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func getAll() async throws -> [ReaderSessionStateEntity] {
    try await database.read { db in try Self.getAll(db) }
  }
  static func getAll(_ db: Database) throws -> [ReaderSessionStateEntity] {
    let query = DatabaseQuery(sql: "SELECT * FROM reader_session_state")
    return try ReaderSessionStateEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func hasAny() async throws -> Bool {
    try await database.read { db in try Self.hasAny(db) }
  }
  static func hasAny(_ db: Database) throws -> Bool {
    let query = DatabaseQuery(sql: "SELECT EXISTS(SELECT 1 FROM reader_session_state LIMIT 1)")
    return try Bool.fetchOne(db, sql: query.sql, arguments: query.arguments) ?? false
  }

  public func getByItemId(itemId: String) async throws -> ReaderSessionStateEntity? {
    try await database.read { db in try Self.getByItemId(db, itemId: itemId) }
  }
  static func getByItemId(_ db: Database, itemId: String) throws -> ReaderSessionStateEntity? {
    let query = DatabaseQuery(
      sql: "SELECT * FROM reader_session_state WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try ReaderSessionStateEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func getByItemIds(itemIds: [String]) async throws -> [ReaderSessionStateEntity] {
    try await database.read { db in try Self.getByItemIds(db, itemIds: itemIds) }
  }
  static func getByItemIds(_ db: Database, itemIds: [String]) throws -> [ReaderSessionStateEntity] {
    let query = DatabaseQuery(
      sql: "SELECT * FROM reader_session_state WHERE itemId IN (:itemIds)",
      bindings: ["itemIds": .list(itemIds.map { $0.databaseValue })])
    return try ReaderSessionStateEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func deleteByItemId(itemId: String) async throws {
    try await database.write { db in try Self.deleteByItemId(db, itemId: itemId) }
  }
  static func deleteByItemId(_ db: Database, itemId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM reader_session_state WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplace(entity: ReaderSessionStateEntity) async throws {
    try await database.write { db in try Self.insertOrReplace(db, entity: entity) }
  }
  static func insertOrReplace(_ db: Database, entity: ReaderSessionStateEntity) throws {
    try entity.insert(db, onConflict: .replace)
  }
}
