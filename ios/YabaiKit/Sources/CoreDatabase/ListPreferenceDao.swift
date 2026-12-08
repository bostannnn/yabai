import CoreModel
import GRDB

public struct ListPreferenceDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func observePreferences() -> AsyncValueObservation<[ListPreferenceEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM list_preferences")
    return observeQuery(database: database, tables: ["list_preferences"]) { db in
      try ListPreferenceEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func observeSettings() -> AsyncValueObservation<[ListSettingEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM list_settings")
    return observeQuery(database: database, tables: ["list_settings"]) { db in
      try ListSettingEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getPreferences(listIds: [String]) async throws -> [ListPreferenceEntity] {
    try await database.read { db in try Self.getPreferences(db, listIds: listIds) }
  }
  static func getPreferences(_ db: Database, listIds: [String]) throws -> [ListPreferenceEntity] {
    let query = DatabaseQuery(
      sql: "SELECT * FROM list_preferences WHERE listId IN (:listIds)",
      bindings: ["listIds": .list(listIds.map { $0.databaseValue })])
    return try ListPreferenceEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func upsertPreferences(preferences: [ListPreferenceEntity]) async throws {
    try await database.write { db in try Self.upsertPreferences(db, preferences: preferences) }
  }
  static func upsertPreferences(_ db: Database, preferences: [ListPreferenceEntity]) throws {
    for record in preferences { try record.insert(db, onConflict: .replace) }
  }

  public func upsertSetting(setting: ListSettingEntity) async throws {
    try await database.write { db in try Self.upsertSetting(db, setting: setting) }
  }
  static func upsertSetting(_ db: Database, setting: ListSettingEntity) throws {
    try setting.insert(db, onConflict: .replace)
  }
}

extension ListPreferenceDao {
  public func setPinned(listIds: [String], pinned: Bool, atEpochMillis: Int64) async throws {
    try await database.write { db in
      let order = ModelStringMap(
        listIds.enumerated().map { ($0.element, atEpochMillis &+ Int64($0.offset)) })
      try Self.change(db, listIds: listIds) { row in
        row.copy {
          if pinned {
            $0.pinnedAtEpochMillis = row.pinnedAtEpochMillis ?? order[row.listId]
            $0.hidden = false
          } else {
            $0.pinnedAtEpochMillis = nil
          }
        }
      }
    }
  }
  public func setHidden(listIds: [String], hidden: Bool) async throws {
    try await database.write { db in
      try Self.change(db, listIds: listIds) { row in
        row.copy {
          $0.hidden = hidden
          if hidden { $0.pinnedAtEpochMillis = nil }
        }
      }
    }
  }
  public func markOpened(listId: String, atEpochMillis: Int64) async throws {
    try await database.write { db in
      try Self.change(db, listIds: [listId]) { row in
        row.copy { $0.openedAtEpochMillis = atEpochMillis }
      }
    }
  }
  private static func change(
    _ db: Database, listIds: [String], change: (ListPreferenceEntity) -> ListPreferenceEntity
  ) throws {
    let kept = ModelStringMap(try getPreferences(db, listIds: listIds).map { ($0.listId, $0) })
    try upsertPreferences(
      db,
      preferences: distinctText(listIds).map { id in
        change(
          kept[id]
            ?? ListPreferenceEntity(
              listId: id, pinnedAtEpochMillis: nil, hidden: false, openedAtEpochMillis: 0))
      })
  }
}
