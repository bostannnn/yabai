import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct SQLiteParityTests {
  @Test("SQLite NOCASE orders mixed-case titles using ASCII case folding")
  func nocase() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    try await dao.insertOrReplaceLibraries(
      libraries: ["zebra", "Beta", "apple", "ALPHA", "éclair", "Éclair"].enumerated().map {
        LibraryEntity(
          id: "\($0.offset)", sourceType: "KAVITA", title: $0.element, remoteId: nil,
          contentType: "BOOKS")
      })
    #expect(
      try await dao.getLibraries().map(\.title) == [
        "ALPHA", "apple", "Beta", "zebra", "Éclair", "éclair",
      ])
  }

  @Test("large and empty IN lists bind safely and catalog deltas cross 900-item chunks")
  func manyBindings() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    let items = (0..<1805).map { book(id: "book-\($0)", title: "Book \($0)") }
    try await dao.replaceSourceCatalog(sourceType: "KAVITA", libraries: [], items: items)
    #expect(try await dao.getLibraryItemsByIds(itemIds: items.map(\.id)).count == 1805)
    #expect(try await dao.getLibraryItemsByIds(itemIds: []).isEmpty)
    try await dao.applySourceCatalogDelta(
      sourceType: "KAVITA", libraries: [], upsertItems: [], removeItemIds: items.map(\.id))
    #expect(try await dao.getItems().isEmpty)
    #expect(try await dao.countGridRoots() == 0)
    #expect(try await dao.getMemberItemIds(rootId: "book-0").isEmpty)
    #expect(try await dao.getDistinctFacetValues(sourceType: "KAVITA", dimension: "FORMAT").isEmpty)
  }

  @Test("Boolean records persist as SQLite integers zero and one")
  func boolStorage() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = ReadingProgressDao(database: db)
    try await dao.insertOrReplace(entity: progress(itemId: "false", updatedAt: 1))
    try await dao.insertOrReplace(
      entity: progress(itemId: "true", updatedAt: 2).copy {
        $0.isFinished = true
        $0.isExplicitUnreadReset = true
      })
    let stored = try await db.read { db in
      try Row.fetchAll(
        db,
        sql:
          "SELECT isFinished, isExplicitUnreadReset, typeof(isFinished) AS storage FROM reading_progress ORDER BY itemId"
      ).map {
        [
          $0["isFinished"] as Int, $0["isExplicitUnreadReset"] as Int,
          ($0["storage"] as String) == "integer" ? 1 : 0,
        ]
      }
    }
    #expect(stored == [[0, 0, 1], [1, 1, 1]])
    #expect(try await dao.getByItemId(itemId: "true")?.isFinished == true)
    #expect(try await dao.getByItemId(itemId: "false")?.isExplicitUnreadReset == false)
  }

  @Test("paging refresh and append report Room offsets and counts")
  func pagingKeys() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [],
      items: (1...5).map {
        book(id: "\($0)", title: "Book \($0)")
      })
    let source = try await dao.pagingGridRootsByTitle(sourceType: "KAVITA")
    let first = try await source.load(loadSize: 2)
    #expect(first.data.map(\.id) == ["1", "2"])
    #expect(first.prevKey == nil && first.nextKey == 2)
    #expect(first.itemsBefore == 0 && first.itemsAfter == 3)
    let next = try await source.load(key: first.nextKey, loadSize: 2)
    #expect(next.data.map(\.id) == ["3", "4"])
    #expect(next.prevKey == 2 && next.nextKey == 4)
    #expect(next.itemsBefore == 2 && next.itemsAfter == 1)
    let last = try await source.load(key: next.nextKey, loadSize: 2)
    #expect(last.data.map(\.id) == ["5"])
    #expect(last.prevKey == 4 && last.nextKey == nil)
    #expect(last.itemsBefore == 4 && last.itemsAfter == 0)
    let empty = try await dao.pagingGridRootsByTitle(sourceType: "LOCAL").load(loadSize: 2)
    #expect(empty.data.isEmpty && empty.prevKey == nil && empty.nextKey == nil)
    #expect(empty.itemsBefore == 0 && empty.itemsAfter == 0)
  }

  @Test(
    "observations emit initially, after commit, and for equal results without deduplication",
    .timeLimit(.minutes(1)))
  func observations() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    var values = dao.observeTitleAlphabetBuckets(sourceType: "KAVITA").makeAsyncIterator()
    #expect(try await values.next() == [])
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [], items: [book(id: "1", title: "Alpha")])
    #expect(try await values.next() == [LibraryAlphabetBucket(firstChar: "a", count: 1)])
    // Same result, different row contents: Room still emits.
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [], items: [book(id: "1", title: "Another")])
    #expect(try await values.next() == [LibraryAlphabetBucket(firstChar: "a", count: 1)])
    // Outside WHERE sourceType, and outside selected columns, but inside the observed table.
    try await dao.replaceSourceCatalog(
      sourceType: "LOCAL", libraries: [],
      items: [book(id: "2", title: "Beta").copy { $0.sourceType = "LOCAL" }])
    #expect(try await values.next() == [LibraryAlphabetBucket(firstChar: "a", count: 1)])
    try await db.write { db in
      try db.execute(sql: "UPDATE library_grid_roots SET description = 'Changed' WHERE id = '1'")
    }
    #expect(try await values.next() == [LibraryAlphabetBucket(firstChar: "a", count: 1)])
    // Unrelated writes and rolled-back writes must not enqueue a value.
    try await UserListDao(database: db).upsertList(list: list(id: "list"))
    do {
      try await db.write { db in
        try db.execute(sql: "UPDATE library_grid_roots SET sortTitleKey = 'wrong'")
        throw ProbeError.rollback
      }
    } catch ProbeError.rollback {}
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [], items: [book(id: "1", title: "Gamma")])
    #expect(try await values.next() == [LibraryAlphabetBucket(firstChar: "g", count: 1)])
  }

  @Test("filtered paging observes all four declared Room tables", .timeLimit(.minutes(1)))
  func invalidations() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [], items: [book(id: "1", title: "Alpha")])
    let source = try await dao.pagingGridRootsFiltered(
      query: dao.buildFilteredGridRootsQuery(
        sourceType: "KAVITA", sortMode: .TITLE, filters: LibraryFilterState()))
    var changes = source.invalidations().makeAsyncIterator()
    #expect(try await changes.next() != nil)
    for sql in [
      "UPDATE library_grid_roots SET title = 'Beta'",
      "UPDATE library_root_facets SET value = 'PDF' WHERE dimension = 'FORMAT'",
      "UPDATE library_root_members SET itemId = '2'",
      "INSERT INTO reading_progress (itemId, locatorType, isFinished, isExplicitUnreadReset, syncState, updatedAtEpochMillis) VALUES ('2', 'PAGE', 0, 0, 'CLEAN', 1)",
    ] {
      try await db.write { try $0.execute(sql: sql) }
      #expect(try await changes.next() != nil)
    }
  }

  @Test("a failed derived-table write rolls back the entire source replacement")
  func atomicReplacement() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    let old = book(id: "old", title: "Old")
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [kavitaLibrary()], items: [old])
    try await db.write {
      try $0.execute(
        sql:
          "CREATE TEMP TRIGGER fail_roots BEFORE INSERT ON library_grid_roots BEGIN SELECT RAISE(ABORT, 'probe'); END"
      )
    }
    await #expect(throws: DatabaseError.self) {
      try await dao.replaceSourceCatalog(
        sourceType: "KAVITA", libraries: [], items: [book(id: "new", title: "New")])
    }
    #expect(try await dao.getItems() == [old])
    #expect(try await dao.getLibraries() == [kavitaLibrary()])
    #expect(try await dao.getGridRootsForSourceType(sourceType: "KAVITA").map(\.id) == ["old"])
    #expect(try await dao.getMemberItemIds(rootId: "old") == ["old"])
  }

  @Test("catalog deltas rebuild both libraries when an item moves")
  func movedLibrary() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    let issue = comicIssue(id: "1", seriesId: "s", title: "Issue")
    try await dao.replaceSourceCatalog(sourceType: "KAVITA", libraries: [], items: [issue])
    try await dao.applySourceCatalogDelta(
      sourceType: "KAVITA", libraries: [], upsertItems: [issue.copy { $0.libraryId = "libB" }])
    #expect(
      try await dao.getGridRootsForSourceType(sourceType: "KAVITA").map(\.id) == [
        "kavita:series:libB::s"
      ])
    #expect(try await dao.getMemberItemIds(rootId: "kavita:series:libA::s").isEmpty)
    #expect(
      try await dao.getDistinctFacetValues(sourceType: "KAVITA", dimension: "LIBRARY") == ["libB"])
  }
}
private enum ProbeError: Error { case rollback }
