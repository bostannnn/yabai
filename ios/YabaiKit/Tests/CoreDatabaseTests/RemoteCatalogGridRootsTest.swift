import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct RemoteCatalogGridRootsTest {
  @Test("replaceSourceCatalog persists grid roots matching in-memory derivation")
  func test1() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
        kavitaBookEntity(id: "kavita:item:book-1", title: "A Standalone Book"),
      ])

    let projectedItems = try await dao.getLibraryItemsForSourceType(
      sourceType: SourceType.KAVITA.rawValue
    ).map { try #require($0.toDomainOrNull()) }
    let expectedRoots = try deriveSeriesGrouping(sourceType: .KAVITA, items: projectedItems).rootItems.byID()
    let persistedRoots = try await dao.getGridRootsForSourceType(
      sourceType: SourceType.KAVITA.rawValue
    ).map { try #require($0.toDomainOrNull()) }.byID()

    expectEqual(expectedRoots, persistedRoots)

    expectEqual(["kavita:series:libA::s1", "kavita:item:book-1"], Set(persistedRoots.keys))
    expectEqual(2, persistedRoots["kavita:series:libA::s1"]!.issueCount)

  }
  @Test("replaceSourceCatalog persists rail sort keys matching the core derivation")
  func test2() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
        kavitaBookEntity(id: "kavita:item:book-1", title: "A Standalone Book"),
      ])

    let projectedItems = try await dao.getLibraryItemsForSourceType(
      sourceType: SourceType.KAVITA.rawValue
    ).map { try #require($0.toDomainOrNull()) }
    let expectedRoots = try deriveSeriesGrouping(sourceType: .KAVITA, items: projectedItems).rootItems.byID()
    let persisted = try await dao.getGridRootsForSourceType(sourceType: SourceType.KAVITA.rawValue)

    expectEqual(["kavita:series:libA::s1", "kavita:item:book-1"], persisted.map { $0.id }.asSet())

    for root in persisted {
      let expected = expectedRoots[root.id]!
      expectEqual(expected.librarySortIndexKey(LibrarySortMode.TITLE), root.sortTitleKey)
      expectEqual(expected.librarySortIndexKey(LibrarySortMode.AUTHOR), root.sortAuthorKey)
      expectEqual(expected.librarySortIndexKey(LibrarySortMode.SERIES), root.sortSeriesKey)
    }

  }
  @Test("replaceSourceCatalog refreshes grid roots when a source is replaced")
  func test3() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
      ])

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [kavitaIssueEntity(id: "kavita:item:9", seriesId: "s2", title: "Series Two #1")])

    let rootIds = try await dao.getGridRootsForSourceType(sourceType: SourceType.KAVITA.rawValue)
      .map { $0.id }.asSet()
    expectEqual(["kavita:series:libA::s2"], rootIds)

  }
  @Test("rebuildAllGridRootsIfEmpty backfills then no-ops")
  func test4() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.insertOrReplaceLibraries(libraries: [
      kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")
    ])
    try await dao.insertOrReplaceItems(items: [
      kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
      kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
    ])
    expectEqual(0, try await dao.countGridRoots())

    try await dao.rebuildAllGridRootsIfEmpty()
    expectEqual(
      ["kavita:series:libA::s1"],
      try await dao.getGridRootsForSourceType(sourceType: SourceType.KAVITA.rawValue).map { $0.id }
        .asSet())

    try await dao.rebuildAllGridRootsIfEmpty()
    expectEqual(1, try await dao.countGridRoots())

  }
  @Test("replaceSourceCatalog persists facet values matching the in-memory facets")
  func test5() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
        kavitaBookEntity(id: "kavita:item:book-1", title: "A Standalone Book"),
      ])

    let projectedItems = try await dao.getLibraryItemsForSourceType(
      sourceType: SourceType.KAVITA.rawValue
    ).map { try #require($0.toDomainOrNull()) }
    let roots = try deriveGridRootsWithMembers(
      sourceType: SourceType.KAVITA, sourceItems: projectedItems
    ).map(\.root)
    let expected = buildLibraryFilterFacets(items: roots)

    expectEqual(
      expected.genres.asSet(),
      try await dao.getDistinctFacetValues(
        sourceType: SourceType.KAVITA.rawValue, dimension: "GENRE"
      ).asSet())
    expectEqual(
      expected.series.asSet(),
      try await dao.getDistinctFacetValues(
        sourceType: SourceType.KAVITA.rawValue, dimension: "SERIES"
      ).asSet())
    expectEqual(
      expected.libraries.asSet(),
      try await dao.getDistinctFacetValues(
        sourceType: SourceType.KAVITA.rawValue, dimension: "LIBRARY"
      ).asSet())
    expectEqual(
      expected.formats.map { $0.rawValue }.asSet(),
      try await dao.getDistinctFacetValues(
        sourceType: SourceType.KAVITA.rawValue, dimension: "FORMAT"
      ).asSet())

  }
  @Test("applySourceCatalogDelta refreshes facets for affected libraries")
  func test6() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "One")])

    try await dao.applySourceCatalogDelta(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      upsertItems: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "One", genre: "Drama")
      ])

    expectEqual(
      ["Drama"],
      try await dao.getDistinctFacetValues(
        sourceType: SourceType.KAVITA.rawValue, dimension: "GENRE"
      ).asSet())

  }
  @Test("replaceSourceCatalog persists root members mapping containers to their issues")
  func test7() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
        kavitaBookEntity(id: "kavita:item:book-1", title: "A Standalone Book"),
      ])

    expectEqual(
      ["kavita:item:1", "kavita:item:2"],
      try await dao.getMemberItemIds(rootId: "kavita:series:libA::s1").asSet())
    expectEqual(
      ["kavita:item:book-1"], try await dao.getMemberItemIds(rootId: "kavita:item:book-1"))
    expectEqual([], try await dao.getMemberItemIds(rootId: "kavita:item:1"))

  }
  @Test("applySourceCatalogDelta grows a series container when an issue is added")
  func test8() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
      ])

    try await dao.applySourceCatalogDelta(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      upsertItems: [kavitaIssueEntity(id: "kavita:item:3", seriesId: "s1", title: "Series One #3")])

    let roots = try await dao.getGridRootsForSourceType(sourceType: SourceType.KAVITA.rawValue)
    expectEqual(["kavita:series:libA::s1"], roots.map { $0.id }.asSet())
    expectEqual(3, roots.only().issueCount)

  }
  @Test("applySourceCatalogDelta removes a series container when its last issues are removed")
  func test9() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [
        kavitaIssueEntity(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        kavitaIssueEntity(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
      ])

    try await dao.applySourceCatalogDelta(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")], upsertItems: [],
      removeItemIds: ["kavita:item:1", "kavita:item:2"])

    expectEqual(
      [],
      try await dao.getGridRootsForSourceType(sourceType: SourceType.KAVITA.rawValue).map { $0.id })

  }
  @Test("applySourceCatalogDelta reconciles standalone roots on add and remove")
  func test10() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      items: [kavitaBookEntity(id: "kavita:item:book-1", title: "Book One")])

    try await dao.applySourceCatalogDelta(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")],
      upsertItems: [kavitaBookEntity(id: "kavita:item:book-2", title: "Book Two")])
    expectEqual(
      ["kavita:item:book-1", "kavita:item:book-2"],
      try await dao.getGridRootsForSourceType(sourceType: SourceType.KAVITA.rawValue).map { $0.id }
        .asSet())

    try await dao.applySourceCatalogDelta(
      sourceType: SourceType.KAVITA.rawValue,
      libraries: [kavitaLibrary(id: "kavita:library:libA", remoteId: "libA")], upsertItems: [],
      removeItemIds: ["kavita:item:book-1"])
    expectEqual(
      ["kavita:item:book-2"],
      try await dao.getGridRootsForSourceType(sourceType: SourceType.KAVITA.rawValue).map { $0.id }
        .asSet())

  }
}
