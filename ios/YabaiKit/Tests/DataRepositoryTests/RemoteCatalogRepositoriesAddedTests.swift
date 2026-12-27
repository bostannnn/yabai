import CoreDatabase
import CoreModel
import Foundation
import GRDB
import Testing

@testable import DataRepository

@Suite(.timeLimit(.minutes(1)))
struct RemoteCatalogRepositoriesAddedTests {
  @Test(arguments: LibrarySortMode.allCases)
  func pagingOrderingConfigAndWindows(sort: LibrarySortMode) async throws {
    let (dao, repository) = try await pagingCatalog()
    let pager: any LibraryGridPager = repository
    let paging = pager.gridRootsPagingData(source: .GRIMMORY, sortMode: sort)
    let rail = [.TITLE, .AUTHOR, .SERIES].contains(sort)
    #expect(paging.config.pageSize == 60)
    #expect(paging.config.prefetchDistance == 60)
    #expect(paging.config.enablePlaceholders == rail)
    #expect(paging.config.initialLoadSize == 180)
    #expect(paging.config.maxSize == (rail ? 360 : nil))
    #expect(paging.config.jumpThreshold == (rail ? 180 : nil))
    let expected: [String]
    switch sort {
    case .AUTHOR: expected = ["d", "c", "b", "a"]
    case .SERIES, .DATE_ADDED: expected = ["b", "d", "a", "c"]
    case .LAST_READ: expected = ["c", "a", "b", "d"]
    case .TITLE, .ISSUE_COUNT, .PAGES: expected = ["a", "b", "c", "d"]
    }
    let source = try await paging.makeSource()
    let first = try await source.load(loadSize: 2)
    #expect(first.data.map(\.id) == Array(expected.prefix(2)))
    #expect(first.prevKey == nil && first.nextKey == 2)
    #expect(first.itemsBefore == 0 && first.itemsAfter == 2)
    let last = try await source.load(key: first.nextKey, loadSize: 2)
    #expect(last.data.map(\.id) == Array(expected.suffix(2)))
    #expect(last.prevKey == 2 && last.nextKey == nil)
    #expect(last.itemsBefore == 2 && last.itemsAfter == 0)
    let beyond = try await source.load(key: 10, loadSize: 2)
    #expect(beyond.data.isEmpty && beyond.prevKey == nil && beyond.nextKey == nil)
    #expect(beyond.itemsBefore == 10 && beyond.itemsAfter == 0)
    await #expect(throws: PagingError.self) { try await source.load(key: -1, loadSize: 2) }
    // Compare every mapped field, not just the ordering ids.
    let roots = try await dao.getGridRootsForSourceType(sourceType: "GRIMMORY").compactMap {
      $0.toDomainOrNull()
    }
    #expect(first.data + last.data == expected.compactMap { id in roots.first { $0.id == id } })

    let filtered = pager.gridRootsPagingData(
      source: .GRIMMORY, sortMode: sort, filters: LibraryFilterState(formats: [.EPUB]))
    let filteredPage = try await filtered.makeSource().load(loadSize: 10)
    let filteredExpected =
      sort == .DATE_ADDED
      ? ["b", "a", "c"] : sort == .LAST_READ ? ["c", "a", "b"] : ["a", "b", "c"]
    #expect(filteredPage.data.map(\.id) == filteredExpected)
    #expect(filteredPage.itemsBefore == 0 && filteredPage.itemsAfter == 0)
    #expect(filtered.config == paging.config)
  }

  @Test func pagingFactoryAfterInvalidation() async throws {
    let (dao, repository) = try await pagingCatalog()
    let paging = repository.gridRootsPagingData(source: .GRIMMORY, sortMode: .TITLE)
    let old = try await paging.makeSource()
    var changes = old.invalidations().makeAsyncIterator()
    #expect(try await changes.next() != nil)  // Register the current generation.
    try await repository.replaceSourceCatalog(
      sourceType: .GRIMMORY, libraries: [], items: [catalogBook("e", "Echo")])
    #expect(try await changes.next() != nil)
    let fresh = try await paging.makeSource()
    #expect(try await fresh.load(loadSize: 60).data.map(\.id) == ["e"])
    #expect(try await dao.countGridRoots() == 1)
  }

  @Test(arguments: LibrarySortMode.allCases)
  func alphabetSectionsAndUpdates(sort: LibrarySortMode) async throws {
    let (dao, repository) = try await pagingCatalog()
    var sections = repository.alphabetSections(source: .GRIMMORY, sortMode: sort)
      .makeAsyncIterator()
    if [.TITLE, .AUTHOR, .SERIES].contains(sort) {
      let expected = ["A", "B", "C", "D"].enumerated().map {
        LibraryAlphabetSection(letter: $0.element, itemOffset: $0.offset)
      }
      #expect(try await sections.next() == expected)
      try await dao.applySourceCatalogDelta(
        sourceType: "GRIMMORY", libraries: [],
        upsertItems: [catalogBook("e", "Echo", author: "Echo", series: "Echo")])
      #expect(
        try await sections.next() == expected + [LibraryAlphabetSection(letter: "E", itemOffset: 4)]
      )
    } else {
      #expect(try await sections.next() == [])
      #expect(try await sections.next() == nil)
    }
  }

  @Test(arguments: LibrarySortMode.allCases)
  func orderedGridRootIdsUsesKotlinFallbackAndLimit(sort: LibrarySortMode) async throws {
    let (_, repository) = try await pagingCatalog()
    let expected =
      sort == .DATE_ADDED
      ? ["b", "d", "a", "c"] : sort == .LAST_READ ? ["c", "a", "b", "d"] : ["a", "b", "c", "d"]
    #expect(
      try await repository.orderedGridRootIds(source: .GRIMMORY, sortMode: sort, limit: 3)
        == Array(expected.prefix(3)))
    #expect(
      try await repository.orderedGridRootIds(source: .GRIMMORY, sortMode: sort, limit: 0) == [])
    #expect(
      try await repository.orderedGridRootIds(source: .GRIMMORY, sortMode: sort, limit: 20)
        == expected)
  }

  @Test func rebuildGridRootsBackfillsOnceAndSwallowsDatabaseFailure() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await dao.insertOrReplaceItems(items: [catalogBook("a", "Alpha")])
    #expect(try await dao.countGridRoots() == 0)
    try await repository.rebuildGridRootsIfEmpty()
    #expect(try await dao.getGridRootsForSourceType(sourceType: "GRIMMORY").map(\.id) == ["a"])
    try await dao.insertOrReplaceItems(items: [catalogBook("b", "Beta")])
    try await repository.rebuildGridRootsIfEmpty()
    #expect(try await dao.getGridRootsForSourceType(sourceType: "GRIMMORY").map(\.id) == ["a"])
    try await dao.deleteGridRootsForSourceType(sourceType: "GRIMMORY")
    try await db.write { db in
      try db.execute(
        sql:
          "CREATE TEMP TRIGGER fail_roots BEFORE INSERT ON library_grid_roots BEGIN SELECT RAISE(ABORT, 'catalog backfill probe'); END"
      )
    }
    // The failed transaction is logged by RemoteCatalogRepo and does not escape the repository.
    try await repository.rebuildGridRootsIfEmpty()
    #expect(try await dao.countGridRoots() == 0)
    #expect(try await dao.getItems().count == 2)
  }

  @Test func memberItemsDeduplicateAcrossChunksInFirstOccurrenceOrder() async throws {
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await dao.insertOrReplaceItems(items: [
      catalogBook("z", "Zebra"), catalogBook("a", "Alpha"), catalogBook("b", "Beta"),
    ])
    let roots = (0...900).map { "root-\($0)" }
    try await dao.insertOrReplaceRootMembers(members: [
      LibraryRootMemberEntity(
        rootId: roots[0], itemId: "z", sourceType: "GRIMMORY", libraryId: "library"),
      LibraryRootMemberEntity(
        rootId: roots[0], itemId: "b", sourceType: "GRIMMORY", libraryId: "library"),
      LibraryRootMemberEntity(
        rootId: roots[900], itemId: "b", sourceType: "GRIMMORY", libraryId: "library"),
      LibraryRootMemberEntity(
        rootId: roots[900], itemId: "a", sourceType: "GRIMMORY", libraryId: "library"),
    ])
    let actual = try await repository.getMemberItemsForRoots(source: .GRIMMORY, rootIds: roots).map(
      \.id)
    let firstChunk = try await dao.getMemberBadgeProjectionsForRoots(
      sourceType: "GRIMMORY", rootIds: Array(roots.prefix(900)))
    let secondChunk = try await dao.getMemberBadgeProjectionsForRoots(
      sourceType: "GRIMMORY", rootIds: Array(roots.suffix(1)))
    #expect(Set(firstChunk.map(\.id)) == ["b", "z"])
    #expect(Set(secondChunk.map(\.id)) == ["a", "b"])
    let expected =
      firstChunk.map(\.id)
      + secondChunk.filter { item in !firstChunk.contains { $0.id == item.id } }.map(\.id)
    #expect(actual == expected)
    #expect(actual.count == 3)
    #expect(try await repository.getMemberItemsForRoots(source: .KAVITA, rootIds: roots).isEmpty)
    #expect(try await repository.getMemberItemsForRoots(source: .GRIMMORY, rootIds: []).isEmpty)
  }

  @Test func itemIdReadsPreserveChunkAndDaoOrderAbove900() async throws {
    let db = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = RemoteCatalogDao(database: db)
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let items = (0..<1200).map { catalogBook(String(format: "%04d", $0), "Book \($0)") }
    try await dao.insertOrReplaceItems(items: items)
    // Reversed input deliberately differs from the SQLite IN-query order. Kotlin concatenates
    // each DAO result in chunk order; it does not restore requested-id order or globally dedupe.
    let requested = items.reversed().map(\.id) + ["1199"]
    let result = try await repository.getItemsByIds(itemIds: requested)
    let expected = items[300..<1200].map(\.id) + items[0..<300].map(\.id) + ["1199"]
    #expect(result.map(\.id) == expected)
  }

  @Test func observationsPickUpWritesAndStopOnCancellation() async throws {
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let library = remoteCatalogLibrary(.GRIMMORY, "library", "Library")
    let item = catalogBook("a", "Alpha")
    let observer = Task { await repository.observeCatalog() }
    defer { observer.cancel() }
    try await repository.replaceSourceCatalog(
      sourceType: .GRIMMORY, libraries: [library], items: [item])
    try await waitForCatalog(repository, libraries: [(try #require(library.toDomainOrNull()))], items: [(try #require(item.toDomainOrNull()))])
    observer.cancel()
    await observer.value
    try await repository.replaceSourceCatalog(sourceType: .GRIMMORY, libraries: [], items: [])
    #expect(repository.getLibraries() == [(try #require(library.toDomainOrNull()))])
    #expect(repository.getItems() == [(try #require(item.toDomainOrNull()))])
    #expect(!repository.isHydratedFlow.value)
  }

  @Test func realDaoReplaceThenReadRoundTripAndCacheIsolation() async throws {
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let library = remoteCatalogLibrary(.GRIMMORY, "library", "Library")
    let item = catalogBook("a", "Alpha").copy {
      $0.description = String(repeating: "A", count: 2000)
    }
    let group = RemoteCatalogSyncGroupEntity(
      sourceType: "GRIMMORY", groupId: "g", libraryId: library.id, fingerprint: "fingerprint",
      updatedAtEpochMillis: 12)
    try await repository.replaceSourceCatalog(
      sourceType: .GRIMMORY, libraries: [library], items: [item], syncGroups: [group])
    #expect(
      try await repository.getStoredSourceCatalog(sourceType: .GRIMMORY)
        == StoredRemoteCatalog(libraries: [library], items: [item]))
    let lookup = try #require(try await repository.getItemById(itemId: item.id))
    #expect(lookup.description == String(repeating: "A", count: 512))
    #expect(
      try await repository.getCatalogSyncGroups(sourceType: .GRIMMORY) == [
        RemoteCatalogSyncGroup(groupId: "g", libraryId: library.id, fingerprint: "fingerprint")
      ])
    #expect(try await repository.shelvesInputItems(source: .GRIMMORY).isEmpty)
    try await dao.database.write { db in
      try db.execute(
        sql:
          "INSERT INTO reading_progress (itemId, locatorType, isFinished, isExplicitUnreadReset, syncState, updatedAtEpochMillis) VALUES ('a', 'PAGE', 0, 0, 'CLEAN', 42)"
      )
    }
    #expect(try await repository.shelvesInputItems(source: .GRIMMORY) == [lookup])
    for (source, url, user) in [
      (SourceType.GRIMMORY, "https://one", "one"), (.KAVITA, "https://one", "one"),
      (.GRIMMORY, "https://two", "one"), (.GRIMMORY, "https://one", "two"),
    ] {
      try await repository.replaceCachedLibraries(
        sourceType: source, baseUrl: url, username: user,
        libraries: [(try #require(library.toDomainOrNull())).copy { $0.sourceType = source }])
    }
    try await repository.replaceCachedLibraries(
      sourceType: .GRIMMORY, baseUrl: "https://one", username: "one", libraries: [])
    #expect(
      try await repository.getCachedLibraries(
        sourceType: .GRIMMORY, baseUrl: "https://one", username: "one"
      ).isEmpty)
    for (source, url, user) in [
      (SourceType.KAVITA, "https://one", "one"), (.GRIMMORY, "https://two", "one"),
      (.GRIMMORY, "https://one", "two"),
    ] {
      #expect(
        try await repository.getCachedLibraries(sourceType: source, baseUrl: url, username: user)
          .count == 1)
    }
  }

  @Test func coldStartSharesObservedReadsAndMapping() async throws {
    let library = remoteCatalogLibrary(.KAVITA, "library", "Library")
    let book = remoteCatalogItem(.KAVITA, "a", "Alpha")
    let dao = FakeRemoteCatalogDao(libraries: [library], items: [book])
    let maps = Recorder(0)
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao) { rows in
      maps.update { $0 += 1 }
      return rows.compactMap { $0.toDomainOrNull() }
    }
    let observer = Task { await repository.observeCatalog() }
    defer { observer.cancel() }
    try await waitForCatalog(repository, libraries: [#require(library.toDomainOrNull())],
      items: [#require(book.toDomainOrNull())])
    #expect(!repository.isHydratedFlow.value)
    try await repository.hydrate()
    #expect(repository.isHydratedFlow.value)
    let reads = dao.state.value
    #expect(reads.libraryObservations + reads.getLibrariesCalls == 1)
    #expect(reads.itemObservations + reads.getLibraryItemsCalls == 1)
    #expect(maps.value == 1)
    dao.observedItemsState.set([])
    try await waitForCatalog(repository, libraries: [#require(library.toDomainOrNull())], items: [])
    #expect(maps.value == 2)
  }

  @Test(arguments: [false, true])
  func hydrationSharesEvenEmptyFirstReadAndFallsBackOnlyOnFailure(failItems: Bool) async throws {
    let dao = FakeRemoteCatalogDao()
    if failItems { dao.state.update { $0.observeItemsFailure = TestError("items") } }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let observe = repository.catalogObservation()
    let hydration = Task { try await repository.hydrate() }
    let observer = Task { await observe() }
    defer { observer.cancel() }
    try await hydration.value
    #expect(repository.isHydratedFlow.value)
    #expect(dao.state.value.getLibrariesCalls == 0)
    #expect(dao.state.value.getLibraryItemsCalls == (failItems ? 1 : 0))
  }

  @Test @MainActor func observerCancelledBeforeFirstValueLetsHydrationFinish() async throws {
    let dao = FakeRemoteCatalogDao(
      libraries: [remoteCatalogLibrary(.KAVITA, "library", "Library")],
      items: [remoteCatalogItem(.KAVITA, "a", "Alpha")])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let observe = repository.catalogObservation()
    // Cancel before yielding the main actor to the registered observer.
    let observer = Task { await observe() }
    observer.cancel()
    try await repository.hydrate()
    await observer.value
    #expect(repository.isHydratedFlow.value)
    #expect(dao.state.value.getLibrariesCalls == 1)
    #expect(dao.state.value.getLibraryItemsCalls == 1)
    #expect(repository.getLibraries().map(\.title) == ["Library"])
    #expect(repository.getItems().map(\.title) == ["Alpha"])
  }

  @Test func hydrateReadsOnceForConcurrentCallers() async throws {
    let dao = FakeRemoteCatalogDao(
      libraries: [remoteCatalogLibrary(.KAVITA, "library", "Library")],
      items: [remoteCatalogItem(.KAVITA, "a", "Alpha")])
    let gate = CatalogTestGate()
    dao.state.update { $0.beforeLibraries = { try await gate.suspend() } }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await withThrowingTaskGroup(of: Void.self) { group in
      for _ in 0..<20 { group.addTask { try await repository.hydrate() } }
      try await gate.waitUntilEntered()
      #expect(dao.state.value.getLibrariesCalls == 1)
      gate.release()
      try await group.waitForAll()
    }
    #expect(dao.state.value.getLibrariesCalls == 1 && dao.state.value.getLibraryItemsCalls == 1)
    #expect(repository.getLibraries().map(\.title) == ["Library"])
    #expect(repository.getItems().map(\.title) == ["Alpha"])
    #expect(repository.isHydratedFlow.value)
  }

  @Test func hydrateFailuresFinishAndAreNotRetried() async throws {
    let dao = FakeRemoteCatalogDao(getItemsFailure: TestError("items"))
    dao.state.update { $0.librariesFailure = TestError("libraries") }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await repository.hydrate()
    try await repository.hydrate()
    #expect(repository.isHydratedFlow.value)
    #expect(repository.getLibraries().isEmpty && repository.getItems().isEmpty)
    #expect(dao.state.value.getLibrariesCalls == 1 && dao.state.value.getLibraryItemsCalls == 1)
  }

  @Test func cancelledHydrationStillPublishesHydratedAndDoesNotPublishRows() async throws {
    let dao = FakeRemoteCatalogDao(libraries: [remoteCatalogLibrary(.KAVITA, "library", "Library")])
    let gate = CatalogTestGate()
    dao.state.update {
      $0.beforeLibraries = {
        try await gate.suspend()
        throw TestError("cancelled database read")
      }
    }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let task = Task { try await repository.hydrate() }
    try await gate.waitUntilEntered()
    task.cancel()
    gate.release()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(repository.isHydratedFlow.value)
    #expect(repository.getLibraries().isEmpty && repository.getItems().isEmpty)
    #expect(dao.state.value.getLibraryItemsCalls == 0)
  }

  @Test func coldSeedNoOps() async throws {
    let item = remoteCatalogItem(.KAVITA, "a", "Alpha")
    let dao = FakeRemoteCatalogDao(items: [item])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await repository.seedItemsByIds(sourceType: .LOCAL, orderedItemIds: [item.id])
    try await repository.seedItemsByIds(sourceType: .KAVITA, orderedItemIds: [])
    try await repository.seedForStartupSource(sourceType: .LOCAL)
    #expect(
      dao.state.value.getLibrariesCalls == 0 && dao.state.value.getLibraryItemsByIdsCalls.isEmpty)
    try await repository.seedItemsByIds(sourceType: .KAVITA, orderedItemIds: [item.id])
    #expect(!repository.isHydratedFlow.value)
    try await repository.seedItemsByIds(sourceType: .KAVITA, orderedItemIds: ["other"])
    #expect(dao.state.value.getLibraryItemsByIdsCalls == [[item.id]])
    let hydratedDao = FakeRemoteCatalogDao()
    let hydrated = DatabaseRemoteCatalogRepository(remoteCatalogDao: hydratedDao)
    try await hydrated.hydrate()
    try await hydrated.seedItemsByIds(sourceType: .KAVITA, orderedItemIds: [item.id])
    #expect(hydratedDao.state.value.getLibrariesCalls == 1)
    #expect(hydratedDao.state.value.getLibraryItemsByIdsCalls.isEmpty)
  }

  @Test func coldSeedCannotShrinkSourceThatGainedItems() async throws {
    let items = [remoteCatalogItem(.KAVITA, "a", "Alpha"), remoteCatalogItem(.KAVITA, "b", "Beta")]
    let dao = FakeRemoteCatalogDao(items: items, observedItems: [])
    let gate = CatalogTestGate()
    dao.state.update { $0.beforeIds = { try await gate.suspend() } }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let observer = Task { await repository.observeCatalog() }
    defer { observer.cancel() }
    let seed = Task {
      try await repository.seedItemsByIds(sourceType: .KAVITA, orderedItemIds: [items[0].id])
    }
    try await gate.waitUntilEntered()
    dao.observedItemsState.set(items.map { $0.toCatalogTestLibraryEntity() })
    try await waitForCatalog(repository, libraries: [], items: items.map { try #require($0.toDomainOrNull()) })
    gate.release()
    try await seed.value
    #expect(repository.getItems() == (try items.map { try #require($0.toDomainOrNull()) }))
    observer.cancel()
    await observer.value
  }

  @Test func startupSeedReplacesOnlyItsSourceKeepingOthersOrder() async throws {
    let oldLibraries = [
      remoteCatalogLibrary(.GRIMMORY, "s", "Z Grimmory"), remoteCatalogLibrary(.KAVITA, "old", "Old"),
      remoteCatalogLibrary(.GRIMMORY, "g", "A Grimmory"),
    ]
    let oldItems = [
      remoteCatalogItem(.GRIMMORY, "s", "Z Grimmory"), remoteCatalogItem(.KAVITA, "old", "Old"),
      remoteCatalogItem(.GRIMMORY, "g", "A Grimmory"),
    ]
    let freshLibraries = [
      remoteCatalogLibrary(.KAVITA, "new-2", "New 2"),
      remoteCatalogLibrary(.KAVITA, "new-1", "New 1"),
    ]
    let freshItems = [
      remoteCatalogItem(.KAVITA, "new-2", "New 2"), remoteCatalogItem(.KAVITA, "new-1", "New 1"),
    ]
    let dao = FakeRemoteCatalogDao(
      libraries: freshLibraries, items: freshItems, observedLibraries: oldLibraries,
      observedItems: oldItems)
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let observer = Task { await repository.observeCatalog() }
    defer { observer.cancel() }
    try await waitForCatalog(
      repository, libraries: oldLibraries.map { try #require($0.toDomainOrNull()) },
      items: oldItems.map { try #require($0.toDomainOrNull()) })
    try await repository.seedForStartupSource(sourceType: .KAVITA)
    #expect(
      repository.getLibraries()
        == (try ([oldLibraries[0], oldLibraries[2]] + freshLibraries).map { try #require($0.toDomainOrNull()) }))
    #expect(
      repository.getItems() == (try ([oldItems[0], oldItems[2]] + freshItems).map { try #require($0.toDomainOrNull()) }))
    #expect(!repository.isHydratedFlow.value)
    observer.cancel()
    await observer.value
  }

  @Test func seriesMemberLookupsForContainersIssuesAndStandaloneSources() async throws {
    let kavita = remoteCatalogItem(.KAVITA, "k", "Kavita")
    let dao = FakeRemoteCatalogDao(items: [kavita])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    for item in [kavita] {
      let source = try #require(SourceType(rawValue: item.sourceType))
      let key = "\(item.libraryId)::series"
      let root = try seriesContainerId(sourceType: source, seriesKey: key)
      dao.state.update { $0.memberIds[root] = [item.id] }
      let container = ReadableItem(
        id: root, sourceType: source, libraryId: item.libraryId,
        remoteId: key, title: "Series", format: .CBZ, kind: .COMIC)
      #expect(try await repository.getSeriesMemberItems(item: container) == [(try #require(item.toDomainOrNull()))])
      #expect(try await repository.getSeriesMemberItems(item: (try #require(item.toDomainOrNull()))) == [(try #require(item.toDomainOrNull()))])
    }
    let callCount = dao.state.value.memberCalls.count
    for source in [SourceType.GRIMMORY, .LOCAL] {
      #expect(
        try await repository.getSeriesMemberItems(
          item: (try #require(remoteCatalogItem(source, "x", "X").toDomainOrNull()))
        ).isEmpty)
    }
    #expect(dao.state.value.memberCalls.count == callCount)
    #expect(
      try await repository.getSeriesMemberItems(
        item: (try #require(kavita.toDomainOrNull())).copy { $0.remoteFileType = "empty-series" }
      ).isEmpty)
    #expect(dao.state.value.getLibraryItemsByIdsCalls.count == 2)
  }

  @Test(arguments: [false, true])
  func cancellationDuringSeedRethrowsWithoutPublishing(cold: Bool) async throws {
    let item = remoteCatalogItem(.KAVITA, "a", "Alpha")
    let dao = FakeRemoteCatalogDao(
      libraries: [remoteCatalogLibrary(.KAVITA, "library", "Library")], items: [item])
    let gate = CatalogTestGate()
    dao.state.update { $0.beforeLibraries = { try await gate.suspend() } }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let task = Task {
      if cold {
        try await repository.seedItemsByIds(sourceType: .KAVITA, orderedItemIds: [item.id])
      } else {
        try await repository.seedForStartupSource(sourceType: .KAVITA)
      }
    }
    try await gate.waitUntilEntered()
    task.cancel()
    gate.release()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(repository.getLibraries().isEmpty && repository.getItems().isEmpty)
    #expect(!repository.isHydratedFlow.value)
    #expect(
      dao.state.value.getLibraryItemsByIdsCalls.isEmpty
        && dao.state.value.getLibraryItemsForSourceTypeCalls.isEmpty)
  }

  @Test(arguments: [false, true])
  func observationFailureOnlyStopsItsOwnCollector(failItems: Bool) async throws {
    let dao = FakeRemoteCatalogDao()
    dao.state.update {
      if failItems {
        $0.observeItemsFailure = TestError("observe items")
      } else {
        $0.observeLibrariesFailure = TestError("observe libraries")
      }
    }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let observer = Task { await repository.observeCatalog() }
    defer { observer.cancel() }
    let library = remoteCatalogLibrary(.KAVITA, "library", "Library")
    let item = remoteCatalogItem(.KAVITA, "a", "Alpha")
    dao.observedLibrariesState.set([library])
    dao.observedItemsState.set([item.toCatalogTestLibraryEntity()])
    try await waitForCatalog(
      repository, libraries: failItems ? [(try #require(library.toDomainOrNull()))] : [],
      items: failItems ? [] : [(try #require(item.toDomainOrNull()))])
    observer.cancel()
    await observer.value
  }

  @Test func compositeOrderAndUpdates() async throws {
    let sample = SampleCatalogRepository()
    let library = remoteCatalogLibrary(.KAVITA, "remote", "Remote")
    let item = remoteCatalogItem(.KAVITA, "a", "Alpha")
    let remote = DatabaseRemoteCatalogRepository(
      remoteCatalogDao: FakeRemoteCatalogDao(libraries: [library], items: [item]))
    let composite = CompositeCatalogRepository(
      sampleCatalogRepository: sample, remoteCatalogRepository: remote)
    var libraries = composite.observeLibraries().makeAsyncIterator()
    var items = composite.observeItems().makeAsyncIterator()
    #expect(try await libraries.next() == sample.getLibraries())
    #expect(try await items.next() == sample.getItems())
    try await remote.hydrate()
    #expect(try await libraries.next() == sample.getLibraries() + [(try #require(library.toDomainOrNull()))])
    #expect(try await items.next() == sample.getItems() + [(try #require(item.toDomainOrNull()))])
    #expect(composite.getLibraries() == sample.getLibraries() + [(try #require(library.toDomainOrNull()))])
    #expect(composite.getItems() == sample.getItems() + [(try #require(item.toDomainOrNull()))])
  }

  @Test func combineWaitsForBothFirstEmissionsAndRetainsEachLatestValue() async throws {
    let sample = AsyncThrowingStream<[Int], any Error>.makeStream()
    let remote = AsyncThrowingStream<[Int], any Error>.makeStream()
    let combined = combineCatalogFlows(ModelFlow { sample.stream }, ModelFlow { remote.stream })
    var values = combined.makeAsyncIterator()
    sample.continuation.yield([1])
    // If combine incorrectly treats the absent remote value as [], next() returns [1].
    remote.continuation.yield([2])
    #expect(try await values.next() == [1, 2])
    sample.continuation.yield([3])
    #expect(try await values.next() == [3, 2])
    remote.continuation.yield([4])
    #expect(try await values.next() == [3, 4])
    remote.continuation.yield([4])
    #expect(try await values.next() == [3, 4])
    sample.continuation.finish()
    remote.continuation.finish()
    #expect(try await values.next() == nil)
  }
}

private func catalogBook(
  _ id: String, _ title: String, author: String = "Author", series: String = "Series",
  date: Int64 = 10, format: FormatType = .EPUB
) -> ReadableItemEntity {
  ReadableItem(
    id: id, sourceType: .GRIMMORY, libraryId: "library", title: title, format: format,
    kind: .BOOK, pageCount: 123, description: "Description", addedAtEpochMillis: date,
    bookMetadata: BookMetadata(author: author, seriesName: series)
  ).toEntity(updatedAtEpochMillis: 1000)
}
private func pagingCatalog() async throws -> (RemoteCatalogDao, DatabaseRemoteCatalogRepository) {
  let db = try UnifiedReaderDatabaseFactory.inMemory()
  let dao = RemoteCatalogDao(database: db)
  let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
  try await repository.replaceSourceCatalog(
    sourceType: .GRIMMORY, libraries: [],
    items: [
      catalogBook("a", "Alpha", author: "Delta", series: "Charlie", date: 20),
      catalogBook("b", "Beta", author: "Charlie", series: "Alpha", date: 40),
      catalogBook("c", "Charlie", author: "Beta", series: "Delta", date: 10),
      catalogBook("d", "Delta", author: "Alpha", series: "Beta", date: 30, format: .PDF),
    ])
  try await db.write { db in
    try db.execute(
      sql:
        "INSERT INTO reading_progress (itemId, locatorType, isFinished, isExplicitUnreadReset, syncState, updatedAtEpochMillis) VALUES ('a', 'PAGE', 0, 0, 'CLEAN', 10), ('c', 'PAGE', 0, 0, 'CLEAN', 20), ('d', 'PAGE', 0, 1, 'CLEAN', 100)"
    )
  }
  return (dao, repository)
}

private final class CatalogTestGate: Sendable {
  private let entered = CurrentValueFlow(false)
  private let released = CurrentValueFlow(false)
  // Deliberately return normally when cancelled, like an I/O API which is not cancellation-aware.
  func suspend() async throws {
    entered.set(true)
    for try await value in released { if value { break } }
  }
  func waitUntilEntered() async throws {
    for try await value in entered { if value { break } }
  }
  func release() { released.set(true) }
}
