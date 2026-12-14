import CoreModel
import GRDB

public struct LibraryTagChoiceDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func observeChoices() -> AsyncValueObservation<[LibraryTagChoiceEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM library_tag_choices")
    return observeQuery(database: database, tables: ["library_tag_choices"]) { db in
      try LibraryTagChoiceEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func putChoices(choices: [LibraryTagChoiceEntity]) async throws {
    try await database.write { db in try Self.putChoices(db, choices: choices) }
  }
  static func putChoices(_ db: Database, choices: [LibraryTagChoiceEntity]) throws {
    for record in choices { try record.insert(db, onConflict: .replace) }
  }
}
