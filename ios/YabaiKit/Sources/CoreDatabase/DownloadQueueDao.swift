import CoreModel
import GRDB

public struct DownloadQueueDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func observeAll() -> AsyncValueObservation<[DownloadQueueEntryEntity]> {
    let query = DatabaseQuery(
      sql: "SELECT * FROM download_queue_entries ORDER BY createdAtEpochMillis DESC")
    return observeQuery(database: database, tables: ["download_queue_entries"]) { db in
      try DownloadQueueEntryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getAll() async throws -> [DownloadQueueEntryEntity] {
    try await database.read { db in try Self.getAll(db) }
  }
  static func getAll(_ db: Database) throws -> [DownloadQueueEntryEntity] {
    let query = DatabaseQuery(
      sql: "SELECT * FROM download_queue_entries ORDER BY createdAtEpochMillis DESC")
    return try DownloadQueueEntryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getById(entryId: String) async throws -> DownloadQueueEntryEntity? {
    try await database.read { db in try Self.getById(db, entryId: entryId) }
  }
  static func getById(_ db: Database, entryId: String) throws -> DownloadQueueEntryEntity? {
    let query = DatabaseQuery(
      sql: "SELECT * FROM download_queue_entries WHERE id = :entryId",
      bindings: ["entryId": .value(entryId.databaseValue)])
    return try DownloadQueueEntryEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplace(entry: DownloadQueueEntryEntity) async throws {
    try await database.write { db in try Self.insertOrReplace(db, entry: entry) }
  }
  static func insertOrReplace(_ db: Database, entry: DownloadQueueEntryEntity) throws {
    try entry.insert(db, onConflict: .replace)
  }

  @discardableResult public func updateStatus(
    entryId: String, status: String, currentItemId: String?, currentItemTitle: String?,
    errorMessage: String?, updatedAtEpochMillis: Int64, completedAtEpochMillis: Int64?
  ) async throws -> Int {
    try await database.write { db in
      try Self.updateStatus(
        db, entryId: entryId, status: status, currentItemId: currentItemId,
        currentItemTitle: currentItemTitle, errorMessage: errorMessage,
        updatedAtEpochMillis: updatedAtEpochMillis, completedAtEpochMillis: completedAtEpochMillis)
    }
  }
  @discardableResult static func updateStatus(
    _ db: Database, entryId: String, status: String, currentItemId: String?,
    currentItemTitle: String?, errorMessage: String?, updatedAtEpochMillis: Int64,
    completedAtEpochMillis: Int64?
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "\n        UPDATE download_queue_entries\n        SET status = :status,\n            currentItemId = :currentItemId,\n            currentItemTitle = :currentItemTitle,\n            errorMessage = :errorMessage,\n            updatedAtEpochMillis = :updatedAtEpochMillis,\n            completedAtEpochMillis = :completedAtEpochMillis\n        WHERE id = :entryId\n        ",
      bindings: [
        "entryId": .value(entryId.databaseValue), "status": .value(status.databaseValue),
        "currentItemId": .value(currentItemId.databaseValue),
        "currentItemTitle": .value(currentItemTitle.databaseValue),
        "errorMessage": .value(errorMessage.databaseValue),
        "updatedAtEpochMillis": .value(updatedAtEpochMillis.databaseValue),
        "completedAtEpochMillis": .value(completedAtEpochMillis.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func updateStatusIfCurrentStatusIn(
    entryId: String, expectedStatuses: [String], status: String, currentItemId: String?,
    currentItemTitle: String?, errorMessage: String?, updatedAtEpochMillis: Int64,
    completedAtEpochMillis: Int64?
  ) async throws -> Int {
    try await database.write { db in
      try Self.updateStatusIfCurrentStatusIn(
        db, entryId: entryId, expectedStatuses: expectedStatuses, status: status,
        currentItemId: currentItemId, currentItemTitle: currentItemTitle,
        errorMessage: errorMessage, updatedAtEpochMillis: updatedAtEpochMillis,
        completedAtEpochMillis: completedAtEpochMillis)
    }
  }
  @discardableResult static func updateStatusIfCurrentStatusIn(
    _ db: Database, entryId: String, expectedStatuses: [String], status: String,
    currentItemId: String?, currentItemTitle: String?, errorMessage: String?,
    updatedAtEpochMillis: Int64, completedAtEpochMillis: Int64?
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "\n        UPDATE download_queue_entries\n        SET status = :status,\n            currentItemId = :currentItemId,\n            currentItemTitle = :currentItemTitle,\n            errorMessage = :errorMessage,\n            updatedAtEpochMillis = :updatedAtEpochMillis,\n            completedAtEpochMillis = :completedAtEpochMillis\n        WHERE id = :entryId AND status IN (:expectedStatuses)\n        ",
      bindings: [
        "entryId": .value(entryId.databaseValue),
        "expectedStatuses": .list(expectedStatuses.map { $0.databaseValue }),
        "status": .value(status.databaseValue),
        "currentItemId": .value(currentItemId.databaseValue),
        "currentItemTitle": .value(currentItemTitle.databaseValue),
        "errorMessage": .value(errorMessage.databaseValue),
        "updatedAtEpochMillis": .value(updatedAtEpochMillis.databaseValue),
        "completedAtEpochMillis": .value(completedAtEpochMillis.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func updateProgress(
    entryId: String, completedItemIdsEncoded: String, currentItemId: String?,
    currentItemTitle: String?, updatedAtEpochMillis: Int64, expectedStatus: String? = nil
  ) async throws -> Int {
    try await database.write { db in
      try Self.updateProgress(
        db, entryId: entryId, completedItemIdsEncoded: completedItemIdsEncoded,
        currentItemId: currentItemId, currentItemTitle: currentItemTitle,
        updatedAtEpochMillis: updatedAtEpochMillis, expectedStatus: expectedStatus)
    }
  }
  @discardableResult static func updateProgress(
    _ db: Database, entryId: String, completedItemIdsEncoded: String, currentItemId: String?,
    currentItemTitle: String?, updatedAtEpochMillis: Int64, expectedStatus: String? = nil
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "\n        UPDATE download_queue_entries\n        SET completedItemIdsEncoded = :completedItemIdsEncoded,\n            currentItemId = :currentItemId,\n            currentItemTitle = :currentItemTitle,\n            updatedAtEpochMillis = :updatedAtEpochMillis\n        WHERE id = :entryId AND (:expectedStatus IS NULL OR status = :expectedStatus)\n        ",
      bindings: [
        "expectedStatus": .value(expectedStatus.databaseValue),
        "entryId": .value(entryId.databaseValue),
        "completedItemIdsEncoded": .value(completedItemIdsEncoded.databaseValue),
        "currentItemId": .value(currentItemId.databaseValue),
        "currentItemTitle": .value(currentItemTitle.databaseValue),
        "updatedAtEpochMillis": .value(updatedAtEpochMillis.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteById(entryId: String) async throws -> Int {
    try await database.write { db in try Self.deleteById(db, entryId: entryId) }
  }
  @discardableResult static func deleteById(_ db: Database, entryId: String) throws -> Int {
    let query = DatabaseQuery(
      sql: "DELETE FROM download_queue_entries WHERE id = :entryId",
      bindings: ["entryId": .value(entryId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }
}
