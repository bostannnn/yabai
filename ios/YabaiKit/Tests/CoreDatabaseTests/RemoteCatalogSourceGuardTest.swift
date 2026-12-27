import CoreModel
import Foundation
import GRDB
import Testing
@testable import CoreDatabase

struct RemoteCatalogSourceGuardTest {
  @Test("SQL allowlist contains exactly the known enum names")
  func allowlist() throws {
    let regex = try NSRegularExpression(pattern: "'([^']+)'")
    let sql = KNOWN_CATALOG_SOURCE_TYPES_SQL
    let names = regex.matches(in: sql, range: NSRange(sql.startIndex..., in: sql)).map {
      (sql as NSString).substring(with: $0.range(at: 1))
    }
    #expect(Set(names) == Set(SourceType.allCases.map(\.rawValue)))
  }
  @Test("a stored STUMP row is hidden without being relabelled or deleted")
  func removedSourceRowsStayOnDisk() async throws {
    let removedSource = "STUMP"
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    try await seed(db, removedSource)
    for source in SourceType.allCases { try await seed(db, source.rawValue) }
    let storedItems = try await dao.getItemsForSourceType(sourceType: removedSource)
    #expect(storedItems.count == 3)
    #expect(storedItems.allSatisfy { $0.sourceType == removedSource })
    #expect(storedItems.allSatisfy { $0.toDomainOrNull() == nil })
    let storedLibraries = try await dao.getCachedLibraries(sourceType: removedSource, baseUrl: "url", username: "user")
    #expect(storedLibraries.count == 1)
    #expect(storedLibraries.first?.sourceType == removedSource)
    #expect(storedLibraries.first?.toDomainOrNull() == nil)
    #expect(try await dao.countGridRoots() == SourceType.allCases.count * 3)
    #expect(try await Set(dao.observeLibraries().firstValue().compactMap { $0.toDomainOrNull() })
      == Set(SourceType.allCases.map { library($0.rawValue) }))
    #expect(try await Set(dao.observeLibraryItems().firstValue().compactMap { $0.toDomainOrNull() })
      == Set(SourceType.allCases.flatMap { source in (1...3).map { item(source.rawValue, $0) } }))
    for source in SourceType.allCases {
      try await assertPages(dao.pagingGridRootsByTitle(sourceType: source.rawValue), (1...3).map { item(source.rawValue, $0) })
    }
  }
  @Test("all six mappers reject unknown source strings and preserve every known source", arguments: ["BOOKORBIT", "STUMP"])
  func sixMappers(unknown: String) async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    for source in SourceType.allCases {
      let library = library(source.rawValue)
      let item = item(source.rawValue, 1)
      try await seed(db, source.rawValue)
      #expect(library.toEntity().toDomainOrNull() == library)
      #expect(library.toRemoteLibraryCacheEntity(baseUrl: "url", username: "user").toDomainOrNull() == library)
      #expect(item.toEntity(updatedAtEpochMillis: 123).toDomainOrNull() == item)
      #expect(try await dao.getLibraryItemById(itemId: item.id)?.toDomainOrNull() == item)
      #expect(item.toGridRootEntity().toDomainOrNull() == item)
      #expect(badge(item).toDomainOrNull() == badgeItem(item))
    }
    let library = library(unknown)
    let item = item(unknown, 1)
    try await seed(db, unknown)
    #expect(library.toEntity().copy { $0.sourceType = unknown }.toDomainOrNull() == nil)
    #expect(library.toRemoteLibraryCacheEntity(baseUrl: "url", username: "user").copy { $0.sourceType = unknown }.toDomainOrNull() == nil)
    #expect(item.toEntity(updatedAtEpochMillis: 123).copy { $0.sourceType = unknown }.toDomainOrNull() == nil)
    #expect(try await dao.getLibraryItemById(itemId: item.id)?.toDomainOrNull() == nil)
    #expect(item.toGridRootEntity().copy { $0.sourceType = unknown }.toDomainOrNull() == nil)
    #expect(badge(item).copy { $0.sourceType = unknown }.toDomainOrNull() == nil)
  }
  @Test("other enum defaults still apply to known sources")
  func enumDefaults() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    let library = library(SourceType.KAVITA.rawValue)
    let expectedLibrary = library.copy { $0.contentType = .UNKNOWN }
    #expect(library.toEntity().copy { $0.contentType = "FUTURE" }.toDomainOrNull() == expectedLibrary)
    #expect(library.toRemoteLibraryCacheEntity(baseUrl: "url", username: "user").copy { $0.contentType = "FUTURE" }.toDomainOrNull() == expectedLibrary)
    let item = item(SourceType.KAVITA.rawValue, 1)
    let entity = item.toEntity(updatedAtEpochMillis: 123).copy { $0.format = "FUTURE"; $0.kind = "FUTURE" }
    try await dao.insertOrReplaceItems(items: [entity])
    #expect(entity.toDomainOrNull() == item)
    #expect(try await dao.getLibraryItemById(itemId: item.id)?.toDomainOrNull() == item)
    #expect(item.toGridRootEntity().copy { $0.format = "FUTURE"; $0.kind = "FUTURE" }.toDomainOrNull() == item)
    #expect(badge(item).copy { $0.format = "FUTURE"; $0.kind = "FUTURE" }.toDomainOrNull() == badgeItem(item))
  }
  @Test("catalog lists and cache drop unknown rows at mapping including observed lists and id lookups")
  func listsAndCache() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    try await seed(db, unknown)
    for source in SourceType.allCases { try await seed(db, source.rawValue) }
    let libraries = Set(SourceType.allCases.map { library($0.rawValue) })
    let items = Set(SourceType.allCases.flatMap { source in (1...3).map { item(source.rawValue, $0) } })
    #expect(try await Set(dao.getLibraries().compactMap { $0.toDomainOrNull() }) == libraries)
    #expect(try await Set(dao.observeLibraries().firstValue().compactMap { $0.toDomainOrNull() }) == libraries)
    #expect(try await Set(dao.getItems().compactMap { $0.toDomainOrNull() }) == items)
    #expect(try await Set(dao.observeItems().firstValue().compactMap { $0.toDomainOrNull() }) == items)
    #expect(try await Set(dao.getLibraryItems().compactMap { $0.toDomainOrNull() }) == items)
    #expect(try await Set(dao.observeLibraryItems().firstValue().compactMap { $0.toDomainOrNull() }) == items)
    let allIds = items.map(\.id) + [item(unknown, 1).id]
    #expect(try await Set(dao.getLibraryItemsByIds(itemIds: allIds).compactMap { $0.toDomainOrNull() }) == items)
    #expect(try await dao.getItemsForSourceType(sourceType: unknown).compactMap { $0.toDomainOrNull() }.isEmpty)
    #expect(try await dao.getLibraryItemsForSourceType(sourceType: unknown).compactMap { $0.toDomainOrNull() }.isEmpty)
    #expect(try await dao.getCachedLibraries(sourceType: unknown, baseUrl: "url", username: "user").compactMap { $0.toDomainOrNull() }.isEmpty)
    for source in SourceType.allCases {
      #expect(try await dao.getCachedLibraries(sourceType: source.rawValue, baseUrl: "url", username: "user").compactMap { $0.toDomainOrNull() } == [library(source.rawValue)])
    }
  }
  @Test("unknown roots never reach a known source's pages counts badges shelves or facets")
  func pagesCountsAndFacets() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    try await seed(db, unknown)
    for source in SourceType.allCases { try await seed(db, source.rawValue) }
    #expect(try await dao.countGridRoots() == SourceType.allCases.count * 3)
    for source in SourceType.allCases.map(\.rawValue) {
      let expected = (1...3).map { item(source, $0) }
      let ids = expected.map(\.id)
      #expect(try await dao.getGridRootsForSourceType(sourceType: source).map { try #require($0.toDomainOrNull()) } == expected)
      #expect(try await dao.getGridRootIdsByTitle(sourceType: source, limit: 2) == Array(ids.prefix(2)))
      #expect(try await dao.getGridRootIdsByDateAdded(sourceType: source, limit: 2) == Array(ids.prefix(2)))
      #expect(try await dao.getGridRootIdsByLastRead(sourceType: source, limit: 2) == Array(ids.prefix(2)))
      let buckets = try await [
        dao.observeTitleAlphabetBuckets(sourceType: source).firstValue(),
        dao.observeAuthorAlphabetBuckets(sourceType: source).firstValue(),
        dao.observeSeriesAlphabetBuckets(sourceType: source).firstValue(),
      ]
      for bucket in buckets { #expect(bucket.reduce(0) { $0 + $1.count } == expected.count) }
      let rootIds = (1...3).map { item(source, $0).id }
      #expect(try await dao.getMemberBadgeProjectionsForRoots(sourceType: source, rootIds: rootIds)
        .map { try #require($0.toDomainOrNull()) }.sorted { $0.id < $1.id } == expected.map(badgeItem))
      #expect(try await dao.getShelvesInputItems(sourceType: source).map(\.id) == Array(ids.prefix(1)))
      #expect(try await dao.getMemberItemIds(rootId: rootIds[0]) == Array(ids.prefix(1)))
      #expect(try await dao.getDistinctFacetValues(sourceType: source, dimension: LibraryFacetDimension.FORMAT.rawValue) == ["EPUB"])
      var pagingSources = try await [
        dao.pagingGridRootsByTitle(sourceType: source),
        dao.pagingGridRootsByAuthor(sourceType: source),
        dao.pagingGridRootsBySeries(sourceType: source),
        dao.pagingGridRootsByDateAdded(sourceType: source),
        dao.pagingGridRootsByLastRead(sourceType: source),
      ]
      for sort in LibrarySortMode.allCases {
        pagingSources.append(try await dao.pagingGridRootsFiltered(query: dao.buildFilteredGridRootsQuery(
          sourceType: source, sortMode: sort, filters: LibraryFilterState(formats: [.EPUB]))))
      }
      for pagingSource in pagingSources { try await assertPages(pagingSource, expected) }
    }
  }
  @Test("unknown persisted roots do not suppress the known catalog backfill")
  func backfill() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    try await seed(db, unknown)
    let knownItem = item(SourceType.GRIMMORY.rawValue, 1)
    try await dao.insertOrReplaceItems(items: [knownItem.toEntity(updatedAtEpochMillis: 123)])
    #expect(try await dao.countGridRoots() == 0)
    try await dao.rebuildAllGridRootsIfEmpty()
    #expect(try await dao.countGridRoots() == 1)
    #expect(try await dao.getGridRootIdsByTitle(sourceType: SourceType.GRIMMORY.rawValue, limit: 10) == [knownItem.id])
    #expect(try await dao.getItemsForSourceType(sourceType: unknown).count == 3)
  }
}

private let unknown = "BOOKORBIT"
private func seed(_ database: any DatabaseWriter, _ source: String) async throws {
  let dao = RemoteCatalogDao(database: database)
  try await dao.insertOrReplaceLibraries(libraries: [library(source).toEntity().copy { $0.sourceType = source }])
  try await dao.insertOrReplaceCachedLibraries(entries: [
    library(source).toRemoteLibraryCacheEntity(baseUrl: "url", username: "user").copy { $0.sourceType = source },
  ])
  for index in 1...3 {
    let item = item(source, index)
    try await dao.insertOrReplaceItems(items: [item.toEntity(updatedAtEpochMillis: 123).copy { $0.sourceType = source }])
    try await dao.insertOrReplaceGridRoots(roots: [item.toGridRootEntity().copy { $0.sourceType = source }])
    try await dao.insertOrReplaceRootFacets(facets: item.toRootFacetEntities().map { $0.copy { $0.sourceType = source } })
    try await dao.insertOrReplaceRootMembers(members: [LibraryRootMemberEntity(rootId: item.id, itemId: item.id, sourceType: source, libraryId: item.libraryId)])
  }
  try await ReadingProgressDao(database: database).insertOrReplace(entity: ReadingProgressEntity(
    itemId: item(source, 1).id, locatorType: "PERCENT", page: nil, cfi: nil, percent: 0.5,
    isFinished: false, isExplicitUnreadReset: false, syncState: "CLEAN", updatedAtEpochMillis: 123))
}
private func library(_ source: String) -> Library {
  Library(id: "\(source):library", sourceType: SourceType(rawValue: source) ?? .GRIMMORY,
    title: "\(source) library", remoteId: "library", contentType: .BOOKS)
}
private func item(_ source: String, _ index: Int) -> ReadableItem {
  ReadableItem(id: "\(source):item:\(index)", sourceType: library(source).sourceType, libraryId: library(source).id,
    remoteId: "remote-\(index)", remoteFileId: "file-\(index)", remoteFileType: "book",
    title: "Book \(index)", format: .EPUB, pageCount: 100,
    coverUrl: "cover", seriesCoverUrl: "series-cover", description: "description", addedAtEpochMillis: 123,
    bookMetadata: BookMetadata(author: "Author", authors: ["Author"], seriesName: "Series"))
}
private func badgeItem(_ item: ReadableItem) -> ReadableItem {
  ReadableItem(id: item.id, sourceType: item.sourceType, libraryId: item.libraryId, remoteId: item.remoteId,
    remoteFileId: item.remoteFileId, remoteFileType: item.remoteFileType, title: item.title,
    format: item.format, kind: item.kind, pageCount: item.pageCount)
}
private func badge(_ item: ReadableItem) -> LibraryMemberBadgeProjection {
  LibraryMemberBadgeProjection(id: item.id, sourceType: item.sourceType.rawValue, libraryId: item.libraryId,
    remoteId: item.remoteId, remoteFileId: item.remoteFileId, remoteFileType: item.remoteFileType, comicSeries: nil,
    title: item.title, format: item.format.rawValue, kind: item.kind.rawValue, pageCount: item.pageCount)
}
private func assertPages(_ pagingSource: LibraryGridPagingSource, _ expected: [ReadableItem]) async throws {
  let page = try await pagingSource.load(loadSize: 2)
  #expect(page.data.map { $0.toDomainOrNull() } == Array(expected.prefix(2)))
  #expect(page.itemsBefore == 0)
  #expect(page.itemsAfter == (expected.isEmpty ? 0 : 1))
  #expect(page.prevKey == nil)
  #expect(page.nextKey == (expected.isEmpty ? nil : 2))
  if !expected.isEmpty {
    let nextKey = try #require(page.nextKey)
    let next = try await pagingSource.load(key: nextKey, loadSize: 2)
    #expect(next.data.map { $0.toDomainOrNull() } == Array(expected.dropFirst(2)))
    #expect(next.itemsBefore == 2)
    #expect(next.itemsAfter == 0)
    #expect(next.nextKey == nil)
  }
}
