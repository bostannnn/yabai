import CoreModel
import GRDB

public struct RemoteCatalogDao: Sendable {
  public let database: any DatabaseWriter
  public init(database: any DatabaseWriter) { self.database = database }

  public func getLibraries() async throws -> [LibraryEntity] {
    try await database.read { db in try Self.getLibraries(db) }
  }
  static func getLibraries(_ db: Database) throws -> [LibraryEntity] {
    let query = DatabaseQuery(sql: "SELECT * FROM libraries ORDER BY title COLLATE NOCASE ASC")
    return try LibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func observeLibraries() -> AsyncValueObservation<[LibraryEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM libraries ORDER BY title COLLATE NOCASE ASC")
    return observeQuery(database: database, tables: ["libraries"]) { db in
      try LibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getItems() async throws -> [ReadableItemEntity] {
    try await database.read { db in try Self.getItems(db) }
  }
  static func getItems(_ db: Database) throws -> [ReadableItemEntity] {
    let query = DatabaseQuery(sql: "SELECT * FROM readable_items ORDER BY title COLLATE NOCASE ASC")
    return try ReadableItemEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func observeItems() -> AsyncValueObservation<[ReadableItemEntity]> {
    let query = DatabaseQuery(sql: "SELECT * FROM readable_items ORDER BY title COLLATE NOCASE ASC")
    return observeQuery(database: database, tables: ["readable_items"]) { db in
      try ReadableItemEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getItemsForSourceType(sourceType: String) async throws -> [ReadableItemEntity] {
    try await database.read { db in try Self.getItemsForSourceType(db, sourceType: sourceType) }
  }
  static func getItemsForSourceType(_ db: Database, sourceType: String) throws
    -> [ReadableItemEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM readable_items WHERE sourceType = :sourceType ORDER BY title COLLATE NOCASE ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try ReadableItemEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getLibraryItems() async throws -> [ReadableItemLibraryEntity] {
    try await database.read { db in try Self.getLibraryItems(db) }
  }
  static func getLibraryItems(_ db: Database) throws -> [ReadableItemLibraryEntity] {
    let query = DatabaseQuery(
      sql:
        "\n    SELECT\n        id,\n        sourceType,\n        libraryId,\n        remoteId,\n        isLocalImport,\n        remoteFileId,\n        remoteFileType,\n        title,\n        format,\n        kind,\n        pageCount,\n        coverUrl,\n        seriesCoverUrl,\n        CASE\n            WHEN description IS NULL THEN NULL\n            ELSE substr(description, 1, 512)\n        END AS description,\n        addedAtEpochMillis,\n        publishedYear,\n        bookAuthor,\n        bookAuthorsJson,\n        bookSeriesName,\n        bookPublishersJson,\n        bookGenresJson,\n        bookTagsJson,\n        bookLanguagesJson,\n        bookMoodsJson,\n        comicSeries,\n        comicIssueTitle,\n        comicVolume,\n        comicIssueNumber,\n        comicWritersJson,\n        comicPencillersJson,\n        comicPublishersJson,\n        comicGenresJson,\n        comicTagsJson,\n        comicLanguagesJson,\n        comicLocationsJson\n    FROM readable_items\n ORDER BY title COLLATE NOCASE ASC"
    )
    return try ReadableItemLibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func observeLibraryItems() -> AsyncValueObservation<[ReadableItemLibraryEntity]> {
    let query = DatabaseQuery(
      sql:
        "\n    SELECT\n        id,\n        sourceType,\n        libraryId,\n        remoteId,\n        isLocalImport,\n        remoteFileId,\n        remoteFileType,\n        title,\n        format,\n        kind,\n        pageCount,\n        coverUrl,\n        seriesCoverUrl,\n        CASE\n            WHEN description IS NULL THEN NULL\n            ELSE substr(description, 1, 512)\n        END AS description,\n        addedAtEpochMillis,\n        publishedYear,\n        bookAuthor,\n        bookAuthorsJson,\n        bookSeriesName,\n        bookPublishersJson,\n        bookGenresJson,\n        bookTagsJson,\n        bookLanguagesJson,\n        bookMoodsJson,\n        comicSeries,\n        comicIssueTitle,\n        comicVolume,\n        comicIssueNumber,\n        comicWritersJson,\n        comicPencillersJson,\n        comicPublishersJson,\n        comicGenresJson,\n        comicTagsJson,\n        comicLanguagesJson,\n        comicLocationsJson\n    FROM readable_items\n ORDER BY title COLLATE NOCASE ASC"
    )
    return observeQuery(database: database, tables: ["readable_items"]) { db in
      try ReadableItemLibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func getLibraryItemsForSourceType(sourceType: String) async throws
    -> [ReadableItemLibraryEntity]
  {
    try await database.read { db in
      try Self.getLibraryItemsForSourceType(db, sourceType: sourceType)
    }
  }
  static func getLibraryItemsForSourceType(_ db: Database, sourceType: String) throws
    -> [ReadableItemLibraryEntity]
  {
    let query = DatabaseQuery(
      sql:
        "\n    SELECT\n        id,\n        sourceType,\n        libraryId,\n        remoteId,\n        isLocalImport,\n        remoteFileId,\n        remoteFileType,\n        title,\n        format,\n        kind,\n        pageCount,\n        coverUrl,\n        seriesCoverUrl,\n        CASE\n            WHEN description IS NULL THEN NULL\n            ELSE substr(description, 1, 512)\n        END AS description,\n        addedAtEpochMillis,\n        publishedYear,\n        bookAuthor,\n        bookAuthorsJson,\n        bookSeriesName,\n        bookPublishersJson,\n        bookGenresJson,\n        bookTagsJson,\n        bookLanguagesJson,\n        bookMoodsJson,\n        comicSeries,\n        comicIssueTitle,\n        comicVolume,\n        comicIssueNumber,\n        comicWritersJson,\n        comicPencillersJson,\n        comicPublishersJson,\n        comicGenresJson,\n        comicTagsJson,\n        comicLanguagesJson,\n        comicLocationsJson\n    FROM readable_items\n WHERE sourceType = :sourceType ORDER BY title COLLATE NOCASE ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try ReadableItemLibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getLibraryItemsByIds(itemIds: [String]) async throws -> [ReadableItemLibraryEntity] {
    try await database.read { db in try Self.getLibraryItemsByIds(db, itemIds: itemIds) }
  }
  static func getLibraryItemsByIds(_ db: Database, itemIds: [String]) throws
    -> [ReadableItemLibraryEntity]
  {
    let query = DatabaseQuery(
      sql:
        "\n    SELECT\n        id,\n        sourceType,\n        libraryId,\n        remoteId,\n        isLocalImport,\n        remoteFileId,\n        remoteFileType,\n        title,\n        format,\n        kind,\n        pageCount,\n        coverUrl,\n        seriesCoverUrl,\n        CASE\n            WHEN description IS NULL THEN NULL\n            ELSE substr(description, 1, 512)\n        END AS description,\n        addedAtEpochMillis,\n        publishedYear,\n        bookAuthor,\n        bookAuthorsJson,\n        bookSeriesName,\n        bookPublishersJson,\n        bookGenresJson,\n        bookTagsJson,\n        bookLanguagesJson,\n        bookMoodsJson,\n        comicSeries,\n        comicIssueTitle,\n        comicVolume,\n        comicIssueNumber,\n        comicWritersJson,\n        comicPencillersJson,\n        comicPublishersJson,\n        comicGenresJson,\n        comicTagsJson,\n        comicLanguagesJson,\n        comicLocationsJson\n    FROM readable_items\n WHERE id IN (:itemIds)",
      bindings: ["itemIds": .list(itemIds.map { $0.databaseValue })])
    return try ReadableItemLibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getLibraryItemById(itemId: String) async throws -> ReadableItemLibraryEntity? {
    try await database.read { db in try Self.getLibraryItemById(db, itemId: itemId) }
  }
  static func getLibraryItemById(_ db: Database, itemId: String) throws
    -> ReadableItemLibraryEntity?
  {
    let query = DatabaseQuery(
      sql:
        "\n    SELECT\n        id,\n        sourceType,\n        libraryId,\n        remoteId,\n        isLocalImport,\n        remoteFileId,\n        remoteFileType,\n        title,\n        format,\n        kind,\n        pageCount,\n        coverUrl,\n        seriesCoverUrl,\n        CASE\n            WHEN description IS NULL THEN NULL\n            ELSE substr(description, 1, 512)\n        END AS description,\n        addedAtEpochMillis,\n        publishedYear,\n        bookAuthor,\n        bookAuthorsJson,\n        bookSeriesName,\n        bookPublishersJson,\n        bookGenresJson,\n        bookTagsJson,\n        bookLanguagesJson,\n        bookMoodsJson,\n        comicSeries,\n        comicIssueTitle,\n        comicVolume,\n        comicIssueNumber,\n        comicWritersJson,\n        comicPencillersJson,\n        comicPublishersJson,\n        comicGenresJson,\n        comicTagsJson,\n        comicLanguagesJson,\n        comicLocationsJson\n    FROM readable_items\n WHERE id = :itemId LIMIT 1",
      bindings: ["itemId": .value(itemId.databaseValue)])
    return try ReadableItemLibraryEntity.fetchOne(db, sql: query.sql, arguments: query.arguments)
  }

  public func getShelvesInputItems(sourceType: String) async throws -> [ReadableItemLibraryEntity] {
    try await database.read { db in try Self.getShelvesInputItems(db, sourceType: sourceType) }
  }
  static func getShelvesInputItems(_ db: Database, sourceType: String) throws
    -> [ReadableItemLibraryEntity]
  {
    let query = DatabaseQuery(
      sql:
        "\n    SELECT\n        id,\n        sourceType,\n        libraryId,\n        remoteId,\n        isLocalImport,\n        remoteFileId,\n        remoteFileType,\n        title,\n        format,\n        kind,\n        pageCount,\n        coverUrl,\n        seriesCoverUrl,\n        CASE\n            WHEN description IS NULL THEN NULL\n            ELSE substr(description, 1, 512)\n        END AS description,\n        addedAtEpochMillis,\n        publishedYear,\n        bookAuthor,\n        bookAuthorsJson,\n        bookSeriesName,\n        bookPublishersJson,\n        bookGenresJson,\n        bookTagsJson,\n        bookLanguagesJson,\n        bookMoodsJson,\n        comicSeries,\n        comicIssueTitle,\n        comicVolume,\n        comicIssueNumber,\n        comicWritersJson,\n        comicPencillersJson,\n        comicPublishersJson,\n        comicGenresJson,\n        comicTagsJson,\n        comicLanguagesJson,\n        comicLocationsJson\n    FROM readable_items\n\n         WHERE sourceType = :sourceType AND id IN (\n             SELECT m.itemId FROM library_root_members m\n             WHERE m.sourceType = :sourceType AND m.rootId IN (\n                 SELECT DISTINCT active.rootId FROM library_root_members active\n                 INNER JOIN reading_progress p ON p.itemId = active.itemId\n                 WHERE active.sourceType = :sourceType\n             )\n         )\n        ",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try ReadableItemLibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getMemberBadgeProjectionsForRoots(sourceType: String, rootIds: [String]) async throws
    -> [LibraryMemberBadgeProjection]
  {
    try await database.read { db in
      try Self.getMemberBadgeProjectionsForRoots(db, sourceType: sourceType, rootIds: rootIds)
    }
  }
  static func getMemberBadgeProjectionsForRoots(
    _ db: Database, sourceType: String, rootIds: [String]
  ) throws -> [LibraryMemberBadgeProjection] {
    let query = DatabaseQuery(
      sql:
        "\n        SELECT id, sourceType, libraryId, remoteId, remoteFileId, remoteFileType, comicSeries, title, format, kind, pageCount\n        FROM readable_items\n        WHERE sourceType = :sourceType AND id IN (\n            SELECT m.itemId FROM library_root_members m\n            WHERE m.sourceType = :sourceType AND m.rootId IN (:rootIds)\n        )\n        ",
      bindings: [
        "sourceType": .value(sourceType.databaseValue),
        "rootIds": .list(rootIds.map { $0.databaseValue }),
      ])
    return try LibraryMemberBadgeProjection.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getGridRootsForSourceType(sourceType: String) async throws -> [LibraryGridRootEntity]
  {
    try await database.read { db in try Self.getGridRootsForSourceType(db, sourceType: sourceType) }
  }
  static func getGridRootsForSourceType(_ db: Database, sourceType: String) throws
    -> [LibraryGridRootEntity]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM library_grid_roots WHERE sourceType = :sourceType ORDER BY title COLLATE NOCASE ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try LibraryGridRootEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func pagingGridRootsByTitle(sourceType: String) async throws -> LibraryGridPagingSource {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM library_grid_roots WHERE sourceType = :sourceType ORDER BY sortTitleKey ASC, title COLLATE NOCASE ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return LibraryGridPagingSource(
      database: database, query: query, observedTables: ["library_grid_roots"])
  }

  public func pagingGridRootsByAuthor(sourceType: String) async throws -> LibraryGridPagingSource {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM library_grid_roots WHERE sourceType = :sourceType ORDER BY sortAuthorKey ASC, title COLLATE NOCASE ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return LibraryGridPagingSource(
      database: database, query: query, observedTables: ["library_grid_roots"])
  }

  public func pagingGridRootsBySeries(sourceType: String) async throws -> LibraryGridPagingSource {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM library_grid_roots WHERE sourceType = :sourceType ORDER BY sortSeriesKey ASC, title COLLATE NOCASE ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return LibraryGridPagingSource(
      database: database, query: query, observedTables: ["library_grid_roots"])
  }

  public func observeTitleAlphabetBuckets(sourceType: String) -> AsyncValueObservation<
    [LibraryAlphabetBucket]
  > {
    let query = DatabaseQuery(
      sql:
        "SELECT substr(sortTitleKey, 1, 1) AS firstChar, COUNT(*) AS count FROM library_grid_roots WHERE sourceType = :sourceType AND sortTitleKey IS NOT NULL GROUP BY firstChar ORDER BY MIN(sortTitleKey) ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return observeQuery(database: database, tables: ["library_grid_roots"]) { db in
      try LibraryAlphabetBucket.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func observeAuthorAlphabetBuckets(sourceType: String) -> AsyncValueObservation<
    [LibraryAlphabetBucket]
  > {
    let query = DatabaseQuery(
      sql:
        "SELECT substr(sortAuthorKey, 1, 1) AS firstChar, COUNT(*) AS count FROM library_grid_roots WHERE sourceType = :sourceType AND sortAuthorKey IS NOT NULL GROUP BY firstChar ORDER BY MIN(sortAuthorKey) ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return observeQuery(database: database, tables: ["library_grid_roots"]) { db in
      try LibraryAlphabetBucket.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func observeSeriesAlphabetBuckets(sourceType: String) -> AsyncValueObservation<
    [LibraryAlphabetBucket]
  > {
    let query = DatabaseQuery(
      sql:
        "SELECT substr(sortSeriesKey, 1, 1) AS firstChar, COUNT(*) AS count FROM library_grid_roots WHERE sourceType = :sourceType AND sortSeriesKey IS NOT NULL GROUP BY firstChar ORDER BY MIN(sortSeriesKey) ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return observeQuery(database: database, tables: ["library_grid_roots"]) { db in
      try LibraryAlphabetBucket.fetchAll(db, sql: query.sql, arguments: query.arguments)
    }
  }

  public func pagingGridRootsByDateAdded(sourceType: String) async throws -> LibraryGridPagingSource
  {
    let query = DatabaseQuery(
      sql:
        "SELECT * FROM library_grid_roots WHERE sourceType = :sourceType ORDER BY addedAtEpochMillis DESC, title COLLATE NOCASE ASC",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return LibraryGridPagingSource(
      database: database, query: query, observedTables: ["library_grid_roots"])
  }

  public func pagingGridRootsByLastRead(sourceType: String) async throws -> LibraryGridPagingSource
  {
    let query = DatabaseQuery(
      sql:
        "\n        SELECT r.* FROM library_grid_roots r\n        LEFT JOIN (\n            SELECT m.rootId AS rootId, MAX(p.updatedAtEpochMillis) AS lastReadAt\n            FROM library_root_members m\n            INNER JOIN reading_progress p ON p.itemId = m.itemId\n            WHERE p.isExplicitUnreadReset = 0\n            GROUP BY m.rootId\n        ) lr ON lr.rootId = r.id\n        WHERE r.sourceType = :sourceType\n        ORDER BY lr.lastReadAt IS NULL, lr.lastReadAt DESC, r.title COLLATE NOCASE ASC\n        ",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return LibraryGridPagingSource(
      database: database, query: query,
      observedTables: ["library_grid_roots", "library_root_members", "reading_progress"])
  }

  public func getGridRootIdsByTitle(sourceType: String, limit: Int) async throws -> [String] {
    try await database.read { db in
      try Self.getGridRootIdsByTitle(db, sourceType: sourceType, limit: limit)
    }
  }
  static func getGridRootIdsByTitle(_ db: Database, sourceType: String, limit: Int) throws
    -> [String]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT id FROM library_grid_roots WHERE sourceType = :sourceType ORDER BY title COLLATE NOCASE ASC LIMIT :limit",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "limit": .value(limit.databaseValue),
      ])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getGridRootIdsByDateAdded(sourceType: String, limit: Int) async throws -> [String] {
    try await database.read { db in
      try Self.getGridRootIdsByDateAdded(db, sourceType: sourceType, limit: limit)
    }
  }
  static func getGridRootIdsByDateAdded(_ db: Database, sourceType: String, limit: Int) throws
    -> [String]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT id FROM library_grid_roots WHERE sourceType = :sourceType ORDER BY addedAtEpochMillis DESC, title COLLATE NOCASE ASC LIMIT :limit",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "limit": .value(limit.databaseValue),
      ])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getGridRootIdsByLastRead(sourceType: String, limit: Int) async throws -> [String] {
    try await database.read { db in
      try Self.getGridRootIdsByLastRead(db, sourceType: sourceType, limit: limit)
    }
  }
  static func getGridRootIdsByLastRead(_ db: Database, sourceType: String, limit: Int) throws
    -> [String]
  {
    let query = DatabaseQuery(
      sql:
        "\n        SELECT r.id FROM library_grid_roots r\n        LEFT JOIN (\n            SELECT m.rootId AS rootId, MAX(p.updatedAtEpochMillis) AS lastReadAt\n            FROM library_root_members m\n            INNER JOIN reading_progress p ON p.itemId = m.itemId\n            WHERE p.isExplicitUnreadReset = 0\n            GROUP BY m.rootId\n        ) lr ON lr.rootId = r.id\n        WHERE r.sourceType = :sourceType\n        ORDER BY lr.lastReadAt IS NULL, lr.lastReadAt DESC, r.title COLLATE NOCASE ASC\n        LIMIT :limit\n        ",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "limit": .value(limit.databaseValue),
      ])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func countGridRoots() async throws -> Int {
    try await database.read { db in try Self.countGridRoots(db) }
  }
  static func countGridRoots(_ db: Database) throws -> Int {
    let query = DatabaseQuery(sql: "SELECT COUNT(*) FROM library_grid_roots WHERE sourceType IN \(KNOWN_CATALOG_SOURCE_TYPES_SQL)")
    return try Int.fetchOne(db, sql: query.sql, arguments: query.arguments) ?? 0
  }

  public func getLibraryItemsForLibrary(libraryId: String) async throws
    -> [ReadableItemLibraryEntity]
  {
    try await database.read { db in try Self.getLibraryItemsForLibrary(db, libraryId: libraryId) }
  }
  static func getLibraryItemsForLibrary(_ db: Database, libraryId: String) throws
    -> [ReadableItemLibraryEntity]
  {
    let query = DatabaseQuery(
      sql:
        "\n    SELECT\n        id,\n        sourceType,\n        libraryId,\n        remoteId,\n        isLocalImport,\n        remoteFileId,\n        remoteFileType,\n        title,\n        format,\n        kind,\n        pageCount,\n        coverUrl,\n        seriesCoverUrl,\n        CASE\n            WHEN description IS NULL THEN NULL\n            ELSE substr(description, 1, 512)\n        END AS description,\n        addedAtEpochMillis,\n        publishedYear,\n        bookAuthor,\n        bookAuthorsJson,\n        bookSeriesName,\n        bookPublishersJson,\n        bookGenresJson,\n        bookTagsJson,\n        bookLanguagesJson,\n        bookMoodsJson,\n        comicSeries,\n        comicIssueTitle,\n        comicVolume,\n        comicIssueNumber,\n        comicWritersJson,\n        comicPencillersJson,\n        comicPublishersJson,\n        comicGenresJson,\n        comicTagsJson,\n        comicLanguagesJson,\n        comicLocationsJson\n    FROM readable_items\n WHERE libraryId = :libraryId ORDER BY title COLLATE NOCASE ASC",
      bindings: ["libraryId": .value(libraryId.databaseValue)])
    return try ReadableItemLibraryEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplaceGridRoots(roots: [LibraryGridRootEntity]) async throws {
    try await database.write { db in try Self.insertOrReplaceGridRoots(db, roots: roots) }
  }
  static func insertOrReplaceGridRoots(_ db: Database, roots: [LibraryGridRootEntity]) throws {
    for record in roots { try record.insert(db, onConflict: .replace) }
  }

  public func deleteGridRootsForSourceType(sourceType: String) async throws {
    try await database.write { db in
      try Self.deleteGridRootsForSourceType(db, sourceType: sourceType)
    }
  }
  static func deleteGridRootsForSourceType(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM library_grid_roots WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteGridRootsForLibrary(libraryId: String) async throws {
    try await database.write { db in try Self.deleteGridRootsForLibrary(db, libraryId: libraryId) }
  }
  static func deleteGridRootsForLibrary(_ db: Database, libraryId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM library_grid_roots WHERE libraryId = :libraryId",
      bindings: ["libraryId": .value(libraryId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func getDistinctFacetValues(sourceType: String, dimension: String) async throws -> [String]
  {
    try await database.read { db in
      try Self.getDistinctFacetValues(db, sourceType: sourceType, dimension: dimension)
    }
  }
  static func getDistinctFacetValues(_ db: Database, sourceType: String, dimension: String) throws
    -> [String]
  {
    let query = DatabaseQuery(
      sql:
        "SELECT DISTINCT value FROM library_root_facets WHERE sourceType = :sourceType AND dimension = :dimension",
      bindings: [
        "sourceType": .value(sourceType.databaseValue),
        "dimension": .value(dimension.databaseValue),
      ])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplaceRootFacets(facets: [LibraryRootFacetEntity]) async throws {
    try await database.write { db in try Self.insertOrReplaceRootFacets(db, facets: facets) }
  }
  static func insertOrReplaceRootFacets(_ db: Database, facets: [LibraryRootFacetEntity]) throws {
    for record in facets { try record.insert(db, onConflict: .replace) }
  }

  public func deleteRootFacetsForSourceType(sourceType: String) async throws {
    try await database.write { db in
      try Self.deleteRootFacetsForSourceType(db, sourceType: sourceType)
    }
  }
  static func deleteRootFacetsForSourceType(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM library_root_facets WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteRootFacetsForLibrary(libraryId: String) async throws {
    try await database.write { db in try Self.deleteRootFacetsForLibrary(db, libraryId: libraryId) }
  }
  static func deleteRootFacetsForLibrary(_ db: Database, libraryId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM library_root_facets WHERE libraryId = :libraryId",
      bindings: ["libraryId": .value(libraryId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func getMemberItemIds(rootId: String) async throws -> [String] {
    try await database.read { db in try Self.getMemberItemIds(db, rootId: rootId) }
  }
  static func getMemberItemIds(_ db: Database, rootId: String) throws -> [String] {
    let query = DatabaseQuery(
      sql: "SELECT itemId FROM library_root_members WHERE rootId = :rootId AND sourceType IN \(KNOWN_CATALOG_SOURCE_TYPES_SQL)",
      bindings: ["rootId": .value(rootId.databaseValue)])
    return try String.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplaceRootMembers(members: [LibraryRootMemberEntity]) async throws {
    try await database.write { db in try Self.insertOrReplaceRootMembers(db, members: members) }
  }
  static func insertOrReplaceRootMembers(_ db: Database, members: [LibraryRootMemberEntity]) throws
  {
    for record in members { try record.insert(db, onConflict: .replace) }
  }

  public func deleteRootMembersForSourceType(sourceType: String) async throws {
    try await database.write { db in
      try Self.deleteRootMembersForSourceType(db, sourceType: sourceType)
    }
  }
  static func deleteRootMembersForSourceType(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM library_root_members WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteRootMembersForLibrary(libraryId: String) async throws {
    try await database.write { db in try Self.deleteRootMembersForLibrary(db, libraryId: libraryId)
    }
  }
  static func deleteRootMembersForLibrary(_ db: Database, libraryId: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM library_root_members WHERE libraryId = :libraryId",
      bindings: ["libraryId": .value(libraryId.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func getCachedLibraries(sourceType: String, baseUrl: String, username: String) async throws
    -> [RemoteLibraryCacheEntity]
  {
    try await database.read { db in
      try Self.getCachedLibraries(db, sourceType: sourceType, baseUrl: baseUrl, username: username)
    }
  }
  static func getCachedLibraries(
    _ db: Database, sourceType: String, baseUrl: String, username: String
  ) throws -> [RemoteLibraryCacheEntity] {
    let query = DatabaseQuery(
      sql:
        "\n        SELECT * FROM remote_library_cache_entries\n        WHERE sourceType = :sourceType AND baseUrl = :baseUrl AND username = :username\n        ORDER BY title COLLATE NOCASE ASC\n        ",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "baseUrl": .value(baseUrl.databaseValue),
        "username": .value(username.databaseValue),
      ])
    return try RemoteLibraryCacheEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func getCatalogSyncGroupsForSourceType(sourceType: String) async throws
    -> [RemoteCatalogSyncGroupEntity]
  {
    try await database.read { db in
      try Self.getCatalogSyncGroupsForSourceType(db, sourceType: sourceType)
    }
  }
  static func getCatalogSyncGroupsForSourceType(_ db: Database, sourceType: String) throws
    -> [RemoteCatalogSyncGroupEntity]
  {
    let query = DatabaseQuery(
      sql:
        "\n        SELECT * FROM remote_catalog_sync_groups\n        WHERE sourceType = :sourceType\n        ",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    return try RemoteCatalogSyncGroupEntity.fetchAll(db, sql: query.sql, arguments: query.arguments)
  }

  public func insertOrReplaceLibraries(libraries: [LibraryEntity]) async throws {
    try await database.write { db in try Self.insertOrReplaceLibraries(db, libraries: libraries) }
  }
  static func insertOrReplaceLibraries(_ db: Database, libraries: [LibraryEntity]) throws {
    for record in libraries { try record.insert(db, onConflict: .replace) }
  }

  public func insertOrReplaceItems(items: [ReadableItemEntity]) async throws {
    try await database.write { db in try Self.insertOrReplaceItems(db, items: items) }
  }
  static func insertOrReplaceItems(_ db: Database, items: [ReadableItemEntity]) throws {
    for record in items { try record.insert(db, onConflict: .replace) }
  }

  public func insertOrReplaceCatalogSyncGroups(groups: [RemoteCatalogSyncGroupEntity]) async throws
  {
    try await database.write { db in try Self.insertOrReplaceCatalogSyncGroups(db, groups: groups) }
  }
  static func insertOrReplaceCatalogSyncGroups(
    _ db: Database, groups: [RemoteCatalogSyncGroupEntity]
  ) throws {
    for record in groups { try record.insert(db, onConflict: .replace) }
  }

  public func insertOrReplaceCachedLibraries(entries: [RemoteLibraryCacheEntity]) async throws {
    try await database.write { db in try Self.insertOrReplaceCachedLibraries(db, entries: entries) }
  }
  static func insertOrReplaceCachedLibraries(_ db: Database, entries: [RemoteLibraryCacheEntity])
    throws
  {
    for record in entries { try record.insert(db, onConflict: .replace) }
  }

  public func deleteItemsForSourceType(sourceType: String) async throws {
    try await database.write { db in try Self.deleteItemsForSourceType(db, sourceType: sourceType) }
  }
  static func deleteItemsForSourceType(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM readable_items WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteItemsForSourceTypeByIds(sourceType: String, itemIds: [String]) async throws {
    try await database.write { db in
      try Self.deleteItemsForSourceTypeByIds(db, sourceType: sourceType, itemIds: itemIds)
    }
  }
  static func deleteItemsForSourceTypeByIds(_ db: Database, sourceType: String, itemIds: [String])
    throws
  {
    let query = DatabaseQuery(
      sql: "DELETE FROM readable_items WHERE sourceType = :sourceType AND id IN (:itemIds)",
      bindings: [
        "sourceType": .value(sourceType.databaseValue),
        "itemIds": .list(itemIds.map { $0.databaseValue }),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteLibrariesForSourceType(sourceType: String) async throws {
    try await database.write { db in
      try Self.deleteLibrariesForSourceType(db, sourceType: sourceType)
    }
  }
  static func deleteLibrariesForSourceType(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM libraries WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteCatalogSyncGroupsForSourceType(sourceType: String) async throws {
    try await database.write { db in
      try Self.deleteCatalogSyncGroupsForSourceType(db, sourceType: sourceType)
    }
  }
  static func deleteCatalogSyncGroupsForSourceType(_ db: Database, sourceType: String) throws {
    let query = DatabaseQuery(
      sql: "DELETE FROM remote_catalog_sync_groups WHERE sourceType = :sourceType",
      bindings: ["sourceType": .value(sourceType.databaseValue)])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteCatalogSyncGroupsForSourceTypeByIds(sourceType: String, groupIds: [String])
    async throws
  {
    try await database.write { db in
      try Self.deleteCatalogSyncGroupsForSourceTypeByIds(
        db, sourceType: sourceType, groupIds: groupIds)
    }
  }
  static func deleteCatalogSyncGroupsForSourceTypeByIds(
    _ db: Database, sourceType: String, groupIds: [String]
  ) throws {
    let query = DatabaseQuery(
      sql:
        "DELETE FROM remote_catalog_sync_groups WHERE sourceType = :sourceType AND groupId IN (:groupIds)",
      bindings: [
        "sourceType": .value(sourceType.databaseValue),
        "groupIds": .list(groupIds.map { $0.databaseValue }),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }

  public func deleteCachedLibraries(sourceType: String, baseUrl: String, username: String)
    async throws
  {
    try await database.write { db in
      try Self.deleteCachedLibraries(
        db, sourceType: sourceType, baseUrl: baseUrl, username: username)
    }
  }
  static func deleteCachedLibraries(
    _ db: Database, sourceType: String, baseUrl: String, username: String
  ) throws {
    let query = DatabaseQuery(
      sql:
        "\n        DELETE FROM remote_library_cache_entries\n        WHERE sourceType = :sourceType AND baseUrl = :baseUrl AND username = :username\n        ",
      bindings: [
        "sourceType": .value(sourceType.databaseValue), "baseUrl": .value(baseUrl.databaseValue),
        "username": .value(username.databaseValue),
      ])
    try db.execute(sql: query.sql, arguments: query.arguments)
  }
}
