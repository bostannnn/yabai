import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct RemoteCatalogGridPagingTest {
  @Test("title paging source loads only the requested window, sorted by title")
  func test1() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: (1...5).map { index in
        book(id: "kavita:item:\(index)", title: String(format: "Book %02d", index))
      })

    let firstPage = try await dao.pagingGridRootsByTitle(sourceType: SourceType.KAVITA.rawValue)
      .load(key: nil, loadSize: 2)

    expectEqual(2, firstPage.data.count)
    expectEqual(["Book 01", "Book 02"], firstPage.data.map { $0.title })
    #expect(firstPage.nextKey != nil)

  }
  @Test("date-added paging source orders newest first")
  func test2() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        book(id: "kavita:item:old", title: "Old", addedAt: 1_000),
        book(id: "kavita:item:new", title: "New", addedAt: 3_000),
        book(id: "kavita:item:mid", title: "Mid", addedAt: 2_000),
      ])

    let firstPage = try await dao.pagingGridRootsByDateAdded(sourceType: SourceType.KAVITA.rawValue)
      .load(key: nil, loadSize: 2)

    expectEqual(["New", "Mid"], firstPage.data.map { $0.title })

  }
  @Test("last-read paging orders roots by max member progress, newest first, no-progress last")
  func test3() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)
    let progressDao = ReadingProgressDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        comicIssue(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        comicIssue(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
        book(id: "kavita:item:book-1", title: "A Book"),
        comicIssue(id: "kavita:item:9", seriesId: "s2", title: "Series Two #1"),
      ])
    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:2", updatedAt: 9_000))
    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:book-1", updatedAt: 5_000))

    let firstPage = try await dao.pagingGridRootsByLastRead(sourceType: SourceType.KAVITA.rawValue)
      .load(key: nil, loadSize: 10)

    expectEqual(
      ["kavita:series:libA::s1", "kavita:item:book-1", "kavita:series:libA::s2"],
      firstPage.data.map { $0.id })

  }
  @Test("last-read root ids match paged order and honour the limit")
  func test4() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)
    let progressDao = ReadingProgressDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        comicIssue(id: "kavita:item:1", seriesId: "s1", title: "Series One #1"),
        comicIssue(id: "kavita:item:2", seriesId: "s1", title: "Series One #2"),
        book(id: "kavita:item:book-1", title: "A Book"),
        comicIssue(id: "kavita:item:9", seriesId: "s2", title: "Series Two #1"),
      ])
    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:2", updatedAt: 9_000))
    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:book-1", updatedAt: 5_000))

    expectEqual(
      ["kavita:series:libA::s1", "kavita:item:book-1", "kavita:series:libA::s2"],
      try await dao.getGridRootIdsByLastRead(sourceType: SourceType.KAVITA.rawValue, limit: 10))

    expectEqual(
      ["kavita:series:libA::s1", "kavita:item:book-1"],
      try await dao.getGridRootIdsByLastRead(sourceType: SourceType.KAVITA.rawValue, limit: 2))

  }
  @Test("last-read order leaves out the rows mark as unread writes, in every query")
  func test5() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)
    let progressDao = ReadingProgressDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        book(id: "kavita:item:read", title: "B Read"),
        book(id: "kavita:item:unread", title: "A Marked Unread"),
        book(id: "kavita:item:never", title: "C Never Opened"),
      ])
    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:read", updatedAt: 5_000))

    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:unread", updatedAt: 9_000).copy {
        $0.percent = nil
        $0.isExplicitUnreadReset = true
      })

    let expected = ["kavita:item:read", "kavita:item:unread", "kavita:item:never"]

    let paged = try await dao.pagingGridRootsByLastRead(sourceType: SourceType.KAVITA.rawValue)
      .load(key: nil, loadSize: 10)
    let filtered = try await dao.pagingGridRootsFiltered(
      query: dao.buildFilteredGridRootsQuery(
        sourceType: SourceType.KAVITA.rawValue, sortMode: LibrarySortMode.LAST_READ,
        filters: LibraryFilterState(formats: [FormatType.EPUB]))
    ).load(key: nil, loadSize: 10)

    expectEqual(expected, (paged).data.map { $0.id })
    expectEqual(
      expected,
      try await dao.getGridRootIdsByLastRead(sourceType: SourceType.KAVITA.rawValue, limit: 10))
    expectEqual(expected, (filtered).data.map { $0.id })

  }
  @Test("date-added root ids order newest first")
  func test6() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        book(id: "kavita:item:old", title: "Old", addedAt: 1_000),
        book(id: "kavita:item:new", title: "New", addedAt: 3_000),
        book(id: "kavita:item:mid", title: "Mid", addedAt: 2_000),
      ])

    expectEqual(
      ["kavita:item:new", "kavita:item:mid", "kavita:item:old"],
      try await dao.getGridRootIdsByDateAdded(sourceType: SourceType.KAVITA.rawValue, limit: 10))

  }
  @Test("shelves input items are progressed items plus their series siblings only")
  func test7() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)
    let progressDao = ReadingProgressDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        comicIssue(id: "kavita:item:1", seriesId: "s1", title: "S1 #1"),
        comicIssue(id: "kavita:item:2", seriesId: "s1", title: "S1 #2"),
        comicIssue(id: "kavita:item:3", seriesId: "s1", title: "S1 #3"),
        book(id: "kavita:item:book-1", title: "A Book"),
        comicIssue(id: "kavita:item:9", seriesId: "s2", title: "S2 #1"),
        comicIssue(id: "kavita:item:10", seriesId: "s2", title: "S2 #2"),
        book(id: "kavita:item:book-2", title: "B Book"),
      ])

    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:2", updatedAt: 5_000))
    try await progressDao.insertOrReplace(
      entity: progress(itemId: "kavita:item:book-1", updatedAt: 6_000))

    let ids = try await dao.getShelvesInputItems(sourceType: SourceType.KAVITA.rawValue).map {
      entity in entity.id
    }.asSet()

    expectEqual(["kavita:item:1", "kavita:item:2", "kavita:item:3", "kavita:item:book-1"], ids)

  }
  @Test(
    "member badge projections for roots return each container's issues and each standalone root itself"
  )
  func test8() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        comicIssue(id: "kavita:item:1", seriesId: "s1", title: "S1 #1").copy {
          $0.remoteFileId = "rf-1"
        }, comicIssue(id: "kavita:item:2", seriesId: "s1", title: "S1 #2"),
        comicIssue(id: "kavita:item:3", seriesId: "s1", title: "S1 #3"),
        book(id: "kavita:item:book-1", title: "A Book"),
        comicIssue(id: "kavita:item:9", seriesId: "s2", title: "S2 #1"),
      ])

    let projections = try await dao.getMemberBadgeProjectionsForRoots(
      sourceType: SourceType.KAVITA.rawValue,
      rootIds: ["kavita:series:libA::s1", "kavita:item:book-1"])
    expectEqual(
      ["kavita:item:1", "kavita:item:2", "kavita:item:3", "kavita:item:book-1"],
      projections.map { $0.id }.asSet())

    let issue = try #require(projections.first { $0.id == "kavita:item:1" })
    expectEqual("s1", issue.remoteFileType)
    expectEqual("CBZ", issue.format)
    expectEqual("rf-1", issue.remoteFileId)

    expectEqual(
      ["kavita:item:1", "kavita:item:2", "kavita:item:3"],
      try await dao.getMemberBadgeProjectionsForRoots(
        sourceType: SourceType.KAVITA.rawValue, rootIds: ["kavita:series:libA::s1"]
      ).map { $0.id }.asSet())

  }
  @Test("title paging orders by sort key and the alphabet buckets give per-letter offsets")
  func test9() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        book(id: "kavita:item:g", title: "Gamma"), book(id: "kavita:item:a", title: "Alpha"),
        book(id: "kavita:item:b1", title: "Beta One"),
        book(id: "kavita:item:b2", title: "Beta Two"),
      ])

    let page = try await dao.pagingGridRootsByTitle(sourceType: SourceType.KAVITA.rawValue).load(
      key: nil, loadSize: 10)
    expectEqual(
      ["kavita:item:a", "kavita:item:b1", "kavita:item:b2", "kavita:item:g"],
      page.data.map { $0.id })

    expectEqual(
      [
        LibraryAlphabetSection(letter: "A", itemOffset: 0),
        LibraryAlphabetSection(letter: "B", itemOffset: 1),
        LibraryAlphabetSection(letter: "G", itemOffset: 3),
      ],
      assembleLibraryAlphabetSections(
        try await dao.observeTitleAlphabetBuckets(sourceType: SourceType.KAVITA.rawValue)
          .firstValue()))

  }
  @Test("the alphabet rail buckets follow writes to the grid roots")
  func test10() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    var emissions = dao.observeTitleAlphabetBuckets(sourceType: "KAVITA").makeAsyncIterator()
    #expect(try await emissions.next() == [])
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [pagingLibrary()],
      items: [
        book(id: "kavita:item:1", title: "Akira"), book(id: "kavita:item:2", title: "Berserk"),
      ])
    #expect(try await emissions.next()?.map { $0.firstChar ?? "" } == ["a", "b"])
    try await dao.replaceSourceCatalog(
      sourceType: "KAVITA", libraries: [pagingLibrary()],
      items: [
        book(id: "kavita:item:1", title: "Akira"), book(id: "kavita:item:2", title: "Berserk"),
        book(id: "kavita:item:3", title: "Claymore"),
      ])
    #expect(try await emissions.next()?.map { $0.firstChar ?? "" } == ["a", "b", "c"])

  }
  @Test func filteredPagingFindsTheSameGenresAsCountsAndSelectAll() async throws {
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let genres = ["Fantasy", "fantasy", "Фэнтези", "фэнтези", "Humour",
                  "Научная фантастика", "Научная Фантастика", "Straße", "Strasse"]
    let rows = genres.enumerated().map { index, genre in
      book(id: "kavita:item:\(index)", title: "\(index)").copy { $0.bookGenresJson = genre }
    }
    try await dao.replaceSourceCatalog(sourceType: "KAVITA", libraries: [pagingLibrary()], items: rows)
    let books = rows.compactMap { $0.toDomainOrNull() }
    let counts = buildContextualLibraryFilterFacets(items: books, filters: .init()).counts
    for (name, expected) in [("fantasy", ["0","1"]), ("Фэнтези", ["2","3"]),
                            ("Научная фантастика", ["5","6"]), ("Straße", ["7"]),
                            ("Strasse", ["8"]), ("Unknown", [])] {
      let filters = LibraryFilterState(genres: [name])
      let query = try await dao.buildFilteredGridRootsQuery(sourceType: "KAVITA", sortMode: .LAST_READ, filters: filters)
      let roots = try await dao.pagingGridRootsFiltered(query: query).load(key: nil, loadSize: 10).data
      #expect(roots.map(\.title) == expected)
      #expect(roots.count == counts.countOf(.Genre, name))
      #expect(Set(roots.map(\.id)) == Set(applyLibraryFilters(items: books, filters: filters).map(\.id)))
    }
  }

  @Test("filtered paging returns only roots matching the content filter, sorted")
  func test11() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: database)

    try await dao.replaceSourceCatalog(
      sourceType: SourceType.KAVITA.rawValue, libraries: [pagingLibrary()],
      items: [
        book(id: "kavita:item:epub", title: "Zed Epub"),
        book(id: "kavita:item:pdf-b", title: "Beta Pdf").copy { $0.format = "PDF" },
        book(id: "kavita:item:pdf-a", title: "Alpha Pdf").copy { $0.format = "PDF" },
      ])

    let query = try await dao.buildFilteredGridRootsQuery(
      sourceType: SourceType.KAVITA.rawValue, sortMode: LibrarySortMode.TITLE,
      filters: LibraryFilterState(formats: [FormatType.PDF]))
    let page = try await dao.pagingGridRootsFiltered(query: query).load(key: nil, loadSize: 10)

    expectEqual(["kavita:item:pdf-a", "kavita:item:pdf-b"], page.data.map { $0.id })

  }
}

private func pagingLibrary() -> LibraryEntity {
  LibraryEntity(
    id: "kavita:library:libA", sourceType: "KAVITA", title: "Library", remoteId: "libA",
    contentType: "BOOKS")
}
