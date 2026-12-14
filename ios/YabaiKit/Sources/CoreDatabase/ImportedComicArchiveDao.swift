import CoreModel
import GRDB

public struct ImportedComicArchiveDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func getAll() async throws -> [ImportedComicArchiveEntity] {
    try await database.read { db in try Self.getAll(db) }
  }
  static func getAll(_ db: Database) throws -> [ImportedComicArchiveEntity] {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM imported_comic_archives ORDER BY CASE WHEN title = '' THEN displayName ELSE title END COLLATE NOCASE ASC, displayName COLLATE NOCASE ASC"
    )
    return try ImportedComicArchiveEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func hasAny() async throws -> Bool {
    try await database.read { db in try Self.hasAny(db) }
  }
  static func hasAny(_ db: Database) throws -> Bool {
    let query = DatabaseQuery(sql: "SELECT EXISTS(SELECT 1 FROM imported_comic_archives LIMIT 1)")
    return try Bool.fetchOne(db, sql: query.sql, arguments: query.arguments) ?? false
  }

  public func getByItemId(itemId: String) async throws -> ImportedComicArchiveEntity? {
    try await database.read { db in try Self.getByItemId(db, itemId: itemId) }
  }
  static func getByItemId(_ db: Database, itemId: String) throws -> ImportedComicArchiveEntity? {
    let query = DatabaseQuery(
      sql: "SELECT * FROM imported_comic_archives WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try ImportedComicArchiveEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func deleteByItemId(itemId: String) async throws {
    try await database.write { db in try Self.deleteByItemId(db, itemId: itemId) }
  }
  static func deleteByItemId(_ db: Database, itemId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM imported_comic_archives WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplace(entity: ImportedComicArchiveEntity) async throws {
    try await database.write { db in try Self.insertOrReplace(db, entity: entity) }
  }
  static func insertOrReplace(_ db: Database, entity: ImportedComicArchiveEntity) throws {
    try entity.insert(db, onConflict: .replace)
  }

  public func insertOrReplace(entities: [ImportedComicArchiveEntity]) async throws {
    try await database.write { db in try Self.insertOrReplace(db, entities: entities) }
  }
  static func insertOrReplace(_ db: Database, entities: [ImportedComicArchiveEntity]) throws {
    for record in entities { try record.insert(db, onConflict: .replace) }
  }
}
