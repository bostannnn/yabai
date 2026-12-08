import CoreModel
import GRDB

public struct ItemDetailsDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func getDetails(itemId: String) async throws -> ItemDetailsEntity? {
    try await database.read { db in try Self.getDetails(db, itemId: itemId) }
  }
  static func getDetails(_ db: Database, itemId: String) throws -> ItemDetailsEntity? {
    let query = DatabaseQuery(
      sql: "SELECT * FROM item_details WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try ItemDetailsEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplace(details: ItemDetailsEntity) async throws {
    try await database.write { db in try Self.insertOrReplace(db, details: details) }
  }
  static func insertOrReplace(_ db: Database, details: ItemDetailsEntity) throws {
    try details.insert(db, onConflict: .replace)
  }

  public func getCatalogDescription(itemId: String) async throws -> String? {
    try await database.read { db in try Self.getCatalogDescription(db, itemId: itemId) }
  }
  static func getCatalogDescription(_ db: Database, itemId: String) throws -> String? {
    let query = DatabaseQuery(
      sql: "SELECT description FROM readable_items WHERE id = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try String.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }
}
