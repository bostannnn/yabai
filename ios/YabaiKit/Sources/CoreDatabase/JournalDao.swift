import CoreModel
import GRDB

public struct JournalDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func observeReadingEvents() -> AsyncValueObservation<[JournalReadingEventEntity]> {
    let query = DatabaseQuery(
      sql: "SELECT * FROM journal_reading_events ORDER BY occurredAtEpochMillis DESC")
    return observeQuery(database: database, tables: ["journal_reading_events"]) { db in
      try JournalReadingEventEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getReadingEvents() async throws -> [JournalReadingEventEntity] {
    try await database.read { db in try Self.getReadingEvents(db) }
  }
  static func getReadingEvents(_ db: Database) throws -> [JournalReadingEventEntity] {
    let query = DatabaseQuery(
      sql: "SELECT * FROM journal_reading_events ORDER BY occurredAtEpochMillis DESC")
    return try JournalReadingEventEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getReadingEventsForItem(itemId: String) async throws -> [JournalReadingEventEntity] {
    try await database.read { db in try Self.getReadingEventsForItem(db, itemId: itemId) }
  }
  static func getReadingEventsForItem(_ db: Database, itemId: String) throws
    -> [JournalReadingEventEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM journal_reading_events WHERE itemId = :itemId ORDER BY occurredAtEpochMillis DESC",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try JournalReadingEventEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getDirtyReadingEventIdsForSource(sourceType: String) async throws -> [String] {
    try await database.read { db in
      try Self.getDirtyReadingEventIdsForSource(db, sourceType: sourceType)
    }
  }
  static func getDirtyReadingEventIdsForSource(_ db: Database, sourceType: String) throws
    -> [String]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT id FROM journal_reading_events WHERE sourceType = :sourceType AND syncState IN ('DIRTY', 'FAILED')",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func updateReadingEvents(
    itemId: String, next: @escaping @Sendable ([JournalReadingEventEntity]) -> JournalReadingEventEntity?
  ) async throws {
    try await database.write { db in
      let events = try Self.getReadingEventsForItem(db, itemId: itemId)
      if let event = next(events) { try Self.insertReadingEvent(db, event: event) }
    }
  }

  public func insertReadingEvent(event: JournalReadingEventEntity) async throws {
    try await database.write { db in try Self.insertReadingEvent(db, event: event) }
  }
  static func insertReadingEvent(_ db: Database, event: JournalReadingEventEntity) throws {
    try event.insert(db, onConflict: .replace)
  }

  public func insertReadingEvents(events: [JournalReadingEventEntity]) async throws {
    try await database.write { db in try Self.insertReadingEvents(db, events: events) }
  }
  static func insertReadingEvents(_ db: Database, events: [JournalReadingEventEntity]) throws {
    for record in events { try record.insert(db, onConflict: .replace) }
  }

  public func observeReadingSessions() -> AsyncValueObservation<[JournalReadingSessionEntity]> {
    let query = DatabaseQuery(
      sql: "SELECT * FROM journal_reading_sessions ORDER BY endedAtEpochMillis DESC")
    return observeQuery(database: database, tables: ["journal_reading_sessions"]) { db in
      try JournalReadingSessionEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getReadingSessionsForItem(itemId: String) async throws
    -> [JournalReadingSessionEntity]
  {
    try await database.read { db in try Self.getReadingSessionsForItem(db, itemId: itemId) }
  }
  static func getReadingSessionsForItem(_ db: Database, itemId: String) throws
    -> [JournalReadingSessionEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM journal_reading_sessions WHERE itemId = :itemId ORDER BY endedAtEpochMillis DESC",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try JournalReadingSessionEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getDirtyReadingSessionIdsForSource(sourceType: String) async throws -> [String] {
    try await database.read { db in
      try Self.getDirtyReadingSessionIdsForSource(db, sourceType: sourceType)
    }
  }
  static func getDirtyReadingSessionIdsForSource(_ db: Database, sourceType: String) throws
    -> [String]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT id FROM journal_reading_sessions WHERE sourceType = :sourceType AND syncState IN ('DIRTY', 'FAILED')",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getDirtyReadingSessionsForSource(sourceType: String) async throws
    -> [JournalReadingSessionEntity]
  {
    try await database.read { db in
      try Self.getDirtyReadingSessionsForSource(db, sourceType: sourceType)
    }
  }
  static func getDirtyReadingSessionsForSource(_ db: Database, sourceType: String) throws
    -> [JournalReadingSessionEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM journal_reading_sessions WHERE sourceType = :sourceType AND syncState IN ('DIRTY', 'FAILED') ORDER BY endedAtEpochMillis ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try JournalReadingSessionEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getLocalReadingSessionsForSource(sourceType: String) async throws
    -> [JournalReadingSessionEntity]
  {
    try await database.read { db in
      try Self.getLocalReadingSessionsForSource(db, sourceType: sourceType)
    }
  }
  static func getLocalReadingSessionsForSource(_ db: Database, sourceType: String) throws
    -> [JournalReadingSessionEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM journal_reading_sessions WHERE sourceType = :sourceType AND remoteSessionId IS NULL AND id LIKE 'local:%'",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try JournalReadingSessionEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  @discardableResult public func markLocalReadingSessionsCleanForSource(sourceType: String)
    async throws -> Int
  {
    try await database.write { db in
      try Self.markLocalReadingSessionsCleanForSource(db, sourceType: sourceType)
    }
  }
  @discardableResult static func markLocalReadingSessionsCleanForSource(
    _ db: Database, sourceType: String
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "UPDATE journal_reading_sessions SET syncState = 'CLEAN' WHERE sourceType = :sourceType AND remoteSessionId IS NULL AND id LIKE 'local:%'",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  public func insertReadingSession(session: JournalReadingSessionEntity) async throws {
    try await database.write { db in try Self.insertReadingSession(db, session: session) }
  }
  static func insertReadingSession(_ db: Database, session: JournalReadingSessionEntity) throws {
    try session.insert(db, onConflict: .replace)
  }

  public func insertReadingSessions(sessions: [JournalReadingSessionEntity]) async throws {
    try await database.write { db in try Self.insertReadingSessions(db, sessions: sessions) }
  }
  static func insertReadingSessions(_ db: Database, sessions: [JournalReadingSessionEntity]) throws
  {
    for record in sessions { try record.insert(db, onConflict: .replace) }
  }

  @discardableResult public func deleteReadingSessionsForItem(itemId: String) async throws -> Int {
    try await database.write { db in try Self.deleteReadingSessionsForItem(db, itemId: itemId) }
  }
  @discardableResult static func deleteReadingSessionsForItem(_ db: Database, itemId: String) throws
    -> Int
  {
    let query = DatabaseQuery(
      sql: "DELETE FROM journal_reading_sessions WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteCleanReadingSessionsForSource(sourceType: String)
    async throws -> Int
  {
    try await database.write { db in
      try Self.deleteCleanReadingSessionsForSource(db, sourceType: sourceType)
    }
  }
  @discardableResult static func deleteCleanReadingSessionsForSource(
    _ db: Database, sourceType: String
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM journal_reading_sessions WHERE sourceType = :sourceType AND syncState = 'CLEAN'",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteCleanReadingSessionsForSourceItems(
    sourceType: String, itemIds: [String]
  ) async throws -> Int {
    try await database.write { db in
      try Self.deleteCleanReadingSessionsForSourceItems(
        db, sourceType: sourceType, itemIds: itemIds)
    }
  }
  @discardableResult static func deleteCleanReadingSessionsForSourceItems(
    _ db: Database, sourceType: String, itemIds: [String]
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM journal_reading_sessions WHERE sourceType = :sourceType AND syncState = 'CLEAN' AND itemId IN (:itemIds)",
      bindings: [
        "sourceType": .value(sourceType.databaseValue),
        "itemIds": .list(itemIds.map { $0.databaseValue }),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteReadingSessionsByIds(sessionIds: [String]) async throws
    -> Int
  {
    try await database.write { db in try Self.deleteReadingSessionsByIds(db, sessionIds: sessionIds)
    }
  }
  @discardableResult static func deleteReadingSessionsByIds(_ db: Database, sessionIds: [String])
    throws -> Int
  {
    let query = DatabaseQuery(
      sql: "DELETE FROM journal_reading_sessions WHERE id IN (:sessionIds)",
      bindings: ["sessionIds": .list(sessionIds.map { $0.databaseValue })])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func updateReadingSessionSyncState(sessionId: String, syncState: String)
    async throws -> Int
  {
    try await database.write { db in
      try Self.updateReadingSessionSyncState(db, sessionId: sessionId, syncState: syncState)
    }
  }
  @discardableResult static func updateReadingSessionSyncState(
    _ db: Database, sessionId: String, syncState: String
  ) throws -> Int {
    let query = DatabaseQuery(
      sql: "UPDATE journal_reading_sessions SET syncState = :syncState WHERE id = :sessionId",
      bindings: [
        "sessionId": .value(sessionId.databaseValue), "syncState": .value(syncState.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteReadingEventsForItem(itemId: String) async throws -> Int {
    try await database.write { db in try Self.deleteReadingEventsForItem(db, itemId: itemId) }
  }
  @discardableResult static func deleteReadingEventsForItem(_ db: Database, itemId: String) throws
    -> Int
  {
    let query = DatabaseQuery(
      sql: "DELETE FROM journal_reading_events WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteFinishedReadingEventsForItemSince(
    itemId: String, sinceEpochMillis: Int64
  ) async throws -> Int {
    try await database.write { db in
      try Self.deleteFinishedReadingEventsForItemSince(
        db, itemId: itemId, sinceEpochMillis: sinceEpochMillis)
    }
  }
  @discardableResult static func deleteFinishedReadingEventsForItemSince(
    _ db: Database, itemId: String, sinceEpochMillis: Int64
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM journal_reading_events WHERE itemId = :itemId AND eventType = 'FINISHED' AND occurredAtEpochMillis >= :sinceEpochMillis",
      bindings: [
        "itemId": .value(itemId.databaseValue),
        "sinceEpochMillis": .value(sinceEpochMillis.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteCleanReadingEventsForSource(sourceType: String) async throws
    -> Int
  {
    try await database.write { db in
      try Self.deleteCleanReadingEventsForSource(db, sourceType: sourceType)
    }
  }
  @discardableResult static func deleteCleanReadingEventsForSource(
    _ db: Database, sourceType: String
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM journal_reading_events WHERE sourceType = :sourceType AND syncState = 'CLEAN'",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteCleanReadingEventsForSourceItems(
    sourceType: String, itemIds: [String]
  ) async throws -> Int {
    try await database.write { db in
      try Self.deleteCleanReadingEventsForSourceItems(db, sourceType: sourceType, itemIds: itemIds)
    }
  }
  @discardableResult static func deleteCleanReadingEventsForSourceItems(
    _ db: Database, sourceType: String, itemIds: [String]
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM journal_reading_events WHERE sourceType = :sourceType AND syncState = 'CLEAN' AND itemId IN (:itemIds)",
      bindings: [
        "sourceType": .value(sourceType.databaseValue),
        "itemIds": .list(itemIds.map { $0.databaseValue }),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  public func observeJournalEntries() -> AsyncValueObservation<[ItemJournalEntryEntity]> {
    let query = DatabaseQuery(
      sql: "SELECT * FROM item_journal_entries ORDER BY updatedAtEpochMillis DESC")
    return observeQuery(database: database, tables: ["item_journal_entries"]) { db in
      try ItemJournalEntryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getJournalEntry(itemId: String) async throws -> ItemJournalEntryEntity? {
    try await database.read { db in try Self.getJournalEntry(db, itemId: itemId) }
  }
  static func getJournalEntry(_ db: Database, itemId: String) throws -> ItemJournalEntryEntity? {
    let query = DatabaseQuery(
      sql: "SELECT * FROM item_journal_entries WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try ItemJournalEntryEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func updateJournalEntry(
    itemId: String, edit: @escaping @Sendable (ItemJournalEntryEntity?) -> ItemJournalEntryEntity
  ) async throws {
    try await database.write { db in
      let existing = try Self.getJournalEntry(db, itemId: itemId)
      try Self.insertJournalEntry(db, entry: edit(existing))
    }
  }

  public func deleteItemJournal(itemId: String) async throws {
    try await database.write { db in
      try Self.deleteReadingEventsForItem(db, itemId: itemId)
      try Self.deleteReadingSessionsForItem(db, itemId: itemId)
      _ = try Self.deleteJournalEntry(db, itemId: itemId)
    }
  }

  public func insertJournalEntry(entry: ItemJournalEntryEntity) async throws {
    try await database.write { db in try Self.insertJournalEntry(db, entry: entry) }
  }
  static func insertJournalEntry(_ db: Database, entry: ItemJournalEntryEntity) throws {
    try entry.insert(db, onConflict: .replace)
  }

  public func insertJournalEntries(entries: [ItemJournalEntryEntity]) async throws {
    try await database.write { db in try Self.insertJournalEntries(db, entries: entries) }
  }
  static func insertJournalEntries(_ db: Database, entries: [ItemJournalEntryEntity]) throws {
    for record in entries { try record.insert(db, onConflict: .replace) }
  }

  public func getDirtyJournalEntriesForSource(sourceType: String) async throws
    -> [ItemJournalEntryEntity]
  {
    try await database.read { db in
      try Self.getDirtyJournalEntriesForSource(db, sourceType: sourceType)
    }
  }
  static func getDirtyJournalEntriesForSource(_ db: Database, sourceType: String) throws
    -> [ItemJournalEntryEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM item_journal_entries WHERE sourceType = :sourceType AND syncState IN ('DIRTY', 'FAILED') ORDER BY updatedAtEpochMillis ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try ItemJournalEntryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getCleanJournalEntriesForSource(sourceType: String) async throws
    -> [ItemJournalEntryEntity]
  {
    try await database.read { db in
      try Self.getCleanJournalEntriesForSource(db, sourceType: sourceType)
    }
  }
  static func getCleanJournalEntriesForSource(_ db: Database, sourceType: String) throws
    -> [ItemJournalEntryEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM item_journal_entries WHERE sourceType = :sourceType AND syncState = 'CLEAN'",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try ItemJournalEntryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  /// Every book of the source with anything in the journal: an entry in any state, an event or a session.
  public func getJournalItemIdsForSource(sourceType: String) async throws -> [String] {
    try await database.read { db in
      try Self.getJournalItemIdsForSource(db, sourceType: sourceType)
    }
  }
  static func getJournalItemIdsForSource(_ db: Database, sourceType: String) throws -> [String] {
    let tables = ["item_journal_entries", "journal_reading_events", "journal_reading_sessions"]
    let query = DatabaseQuery(
      sql: tables.map { "SELECT itemId FROM \($0) WHERE sourceType = :sourceType" }.joined(
        separator: " UNION "),
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getDirtyJournalEntryIdsForSource(sourceType: String) async throws -> [String] {
    try await database.read { db in
      try Self.getDirtyJournalEntryIdsForSource(db, sourceType: sourceType)
    }
  }
  static func getDirtyJournalEntryIdsForSource(_ db: Database, sourceType: String) throws
    -> [String]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT itemId FROM item_journal_entries WHERE sourceType = :sourceType AND syncState IN ('DIRTY', 'FAILED')",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  @discardableResult public func deleteCleanJournalEntriesForSource(sourceType: String) async throws
    -> Int
  {
    try await database.write { db in
      try Self.deleteCleanJournalEntriesForSource(db, sourceType: sourceType)
    }
  }
  @discardableResult static func deleteCleanJournalEntriesForSource(
    _ db: Database, sourceType: String
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM item_journal_entries WHERE sourceType = :sourceType AND syncState = 'CLEAN'",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteCleanJournalEntriesForSourceItems(
    sourceType: String, itemIds: [String]
  ) async throws -> Int {
    try await database.write { db in
      try Self.deleteCleanJournalEntriesForSourceItems(db, sourceType: sourceType, itemIds: itemIds)
    }
  }
  @discardableResult static func deleteCleanJournalEntriesForSourceItems(
    _ db: Database, sourceType: String, itemIds: [String]
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM item_journal_entries WHERE sourceType = :sourceType AND syncState = 'CLEAN' AND itemId IN (:itemIds)",
      bindings: [
        "sourceType": .value(sourceType.databaseValue),
        "itemIds": .list(itemIds.map { $0.databaseValue }),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func deleteJournalEntry(itemId: String) async throws -> Int {
    try await database.write { db in try Self.deleteJournalEntry(db, itemId: itemId) }
  }
  @discardableResult static func deleteJournalEntry(_ db: Database, itemId: String) throws -> Int {
    let query = DatabaseQuery(
      sql: "DELETE FROM item_journal_entries WHERE itemId = :itemId",
      bindings: ["itemId": .value(itemId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  public func settleJournalEntry(
    uploaded: ItemJournalEntryEntity, syncState: String, note: JournalReviewNoteUpdate
  ) async throws {
    try await database.write { db in
      guard let current = try Self.getJournalEntry(db, itemId: uploaded.itemId) else { return }
      // A new local edit still needs the server's note id for its next upload.
      if case .replace(let id) = note,
        current.remoteReviewNoteId.map(textKey) == uploaded.remoteReviewNoteId.map(textKey),
        id.map(textKey) != uploaded.remoteReviewNoteId.map(textKey)
      {
        try Self.updateJournalEntryRemoteReviewNoteId(db, itemId: uploaded.itemId, remoteReviewNoteId: id)
      }
      if current == uploaded {
        try Self.updateJournalEntrySyncState(db, itemId: uploaded.itemId, syncState: syncState)
      }
    }
  }

  @discardableResult public func updateJournalEntrySyncState(itemId: String, syncState: String)
    async throws -> Int
  {
    try await database.write { db in
      try Self.updateJournalEntrySyncState(db, itemId: itemId, syncState: syncState)
    }
  }
  @discardableResult static func updateJournalEntrySyncState(
    _ db: Database, itemId: String, syncState: String
  ) throws -> Int {
    let query = DatabaseQuery(
      sql: "UPDATE item_journal_entries SET syncState = :syncState WHERE itemId = :itemId",
      bindings: [
        "itemId": .value(itemId.databaseValue), "syncState": .value(syncState.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }

  @discardableResult public func updateJournalEntryRemoteReviewNoteId(
    itemId: String, remoteReviewNoteId: String?
  ) async throws -> Int {
    try await database.write { db in
      try Self.updateJournalEntryRemoteReviewNoteId(
        db, itemId: itemId, remoteReviewNoteId: remoteReviewNoteId)
    }
  }
  @discardableResult static func updateJournalEntryRemoteReviewNoteId(
    _ db: Database, itemId: String, remoteReviewNoteId: String?
  ) throws -> Int {
    let query = DatabaseQuery(
      sql:
        "UPDATE item_journal_entries SET remoteReviewNoteId = :remoteReviewNoteId WHERE itemId = :itemId",
      bindings: [
        "itemId": .value(itemId.databaseValue),
        "remoteReviewNoteId": .value(remoteReviewNoteId.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
    return db.changesCount
  }
}
