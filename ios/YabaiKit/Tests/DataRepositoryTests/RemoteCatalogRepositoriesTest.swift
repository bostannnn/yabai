import CoreDatabase
import CoreModel
import Foundation
import GRDB
import Testing

@testable import DataRepository

@Suite(.timeLimit(.minutes(1)))
struct RemoteCatalogRepositoriesTest {
  @Test("room remote catalog repository hydrates cached libraries and items on demand")
  func roomRemoteCatalogRepositoryHydratesCachedLibrariesAndItemsOnDemand() async throws {
    let library = LibraryEntity(
      id: SourceType.GRIMMORY.remoteLibraryId("books"), sourceType: "GRIMMORY",
      title: "Books", remoteId: "books", contentType: "BOOKS")
    let book = remoteCatalogItem(.GRIMMORY, "book-1", "Book 1").copy {
      $0.libraryId = library.id
      $0.remoteFileId = "11"
      $0.remoteFileType = "EPUB"
      $0.format = "EPUB"
      $0.kind = "BOOK"
      $0.pageCount = 200
      $0.addedAtEpochMillis = 10
      $0.bookAuthor = "Author"
      $0.updatedAtEpochMillis = 10
    }
    let dao = FakeRemoteCatalogDao(libraries: [library], items: [book])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    #expect(repository.getItems().isEmpty && repository.getLibraries().isEmpty)
    #expect(dao.state.value.getLibrariesCalls == 0)
    try await repository.hydrate()
    var libraries = repository.observeLibraries().makeAsyncIterator()
    var items = repository.observeItems().makeAsyncIterator()
    #expect(try await libraries.next()?.map(\.title) == ["Books"])
    #expect(try await items.next()?.map(\.title) == ["Book 1"])
  }

  @Test(
    "room remote catalog repository startup seed reads selected source cache without hydrating catalog"
  )
  func roomRemoteCatalogRepositoryStartupSeedReadsSelectedSourceCacheWithoutHydratingCatalog()
    async throws
  {
    let existingLibrary = remoteCatalogLibrary(.GRIMMORY, "existing-books", "Existing Books")
    let cachedLibrary = remoteCatalogLibrary(.KAVITA, "cached-comics", "Cached Comics")
    let otherLibrary = remoteCatalogLibrary(.GRIMMORY, "other-comics", "Other Comics")
    let existingItem = remoteCatalogItem(.GRIMMORY, "existing-book", "Existing Book")
    let cachedItem = remoteCatalogItem(.KAVITA, "cached-issue", "Cached Issue")
    let otherItem = remoteCatalogItem(.GRIMMORY, "other-issue", "Other Issue")
    let dao = FakeRemoteCatalogDao(
      libraries: [cachedLibrary, otherLibrary], items: [cachedItem, otherItem],
      observedLibraries: [existingLibrary], observedItems: [existingItem])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let observer = Task { await repository.observeCatalog() }
    defer { observer.cancel() }
    try await waitForCatalog(
      repository, libraries: [(try #require(existingLibrary.toDomainOrNull()))], items: [(try #require(existingItem.toDomainOrNull()))])
    try await repository.seedForStartupSource(sourceType: .KAVITA)
    #expect(Set(repository.getLibraries().map(\.title)) == ["Existing Books", "Cached Comics"])
    #expect(Set(repository.getItems().map(\.title)) == ["Existing Book", "Cached Issue"])
    #expect(!repository.isHydratedFlow.value)
    #expect(dao.state.value.getLibraryItemsForSourceTypeCalls == ["KAVITA"])
    #expect(dao.state.value.getLibraryItemsCalls == 0)
    observer.cancel()
    await observer.value
  }

  @Test("cold start seed loads only the requested item ids without hydrating")
  func coldStartSeedLoadsOnlyTheRequestedItemIdsWithoutHydrating() async throws {
    let library = remoteCatalogLibrary(.KAVITA, "comics", "Comics")
    let items = (1...4).map { remoteCatalogItem(.KAVITA, "issue-\($0)", "Issue \($0)") }
    let dao = FakeRemoteCatalogDao(
      libraries: [library], items: items, observedLibraries: [], observedItems: [])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let requested = [items[2].id, items[0].id]
    try await repository.seedItemsByIds(sourceType: .KAVITA, orderedItemIds: requested)
    #expect(
      Set(repository.getItems().filter { $0.sourceType == .KAVITA }.map(\.title)) == [
        "Issue 3", "Issue 1",
      ])
    #expect(dao.state.value.getLibraryItemsByIdsCalls == [requested])
    #expect(!repository.isHydratedFlow.value)
  }

  @Test("room remote catalog repository still reports hydrated when initial item seed fails")
  func roomRemoteCatalogRepositoryStillReportsHydratedWhenInitialItemSeedFails() async throws {
    let dao = FakeRemoteCatalogDao(getItemsFailure: TestError("boom"))
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await repository.hydrate()
    var hydrated = repository.isHydratedFlow.makeAsyncIterator()
    #expect(try await hydrated.next() == true)
  }

  @Test("room remote catalog repository persists cached remote libraries by source and account")
  func roomRemoteCatalogRepositoryPersistsCachedRemoteLibrariesBySourceAndAccount() async throws {
    // Kotlin inherits replaceCachedLibraries from the DAO: exercise the real transaction here.
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await repository.replaceCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader",
      libraries: [
        Library(
          id: SourceType.KAVITA.remoteLibraryId("comics"), sourceType: .KAVITA,
          title: "Comics", remoteId: "comics", contentType: .COMICS)
      ])
    let cached = try await repository.getCachedLibraries(
      sourceType: .KAVITA, baseUrl: "https://kavita.example", username: "reader")
    #expect(cached.map(\.title) == ["Comics"])
  }

  @Test("room remote catalog repository applies source catalog delta")
  func roomRemoteCatalogRepositoryAppliesSourceCatalogDelta() async throws {
    let unchanged = remoteCatalogItem(.KAVITA, "unchanged", "Unchanged")
    let removed = remoteCatalogItem(.KAVITA, "removed", "Removed")
    let other = remoteCatalogItem(.GRIMMORY, "other", "Other")
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    try await dao.insertOrReplaceLibraries(libraries: [
      remoteCatalogLibrary(.KAVITA, "old-comics", "Old Comics")
    ])
    try await dao.insertOrReplaceItems(items: [unchanged, removed, other])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await repository.applySourceCatalogDelta(
      delta: RemoteCatalogDelta(
        sourceType: .KAVITA,
        libraries: [remoteCatalogLibrary(.KAVITA, "new-comics", "New Comics")],
        upsertItems: [remoteCatalogItem(.KAVITA, "changed", "Changed")],
        removeItemIds: [removed.id],
        syncGroups: [
          RemoteCatalogSyncGroupEntity(
            sourceType: "KAVITA", groupId: "new-group",
            libraryId: SourceType.KAVITA.remoteLibraryId("new-comics"), fingerprint: "fingerprint",
            updatedAtEpochMillis: 1000)
        ]))
    #expect(
      Set(try await repository.getItemsForSourceType(sourceType: .KAVITA).map(\.title)) == [
        "Unchanged", "Changed",
      ])
    #expect(
      try await repository.getItemsForSourceType(sourceType: .GRIMMORY).map(\.title) == ["Other"])
    #expect(
      try await repository.getCatalogSyncGroups(sourceType: .KAVITA).map(\.groupId) == ["new-group"]
    )
  }

  @Test("readable item lookup resolves items by id via bounded queries")
  func readableItemLookupResolvesItemsByIdViaBoundedQueries() async throws {
    let alpha = remoteCatalogItem(.KAVITA, "a", "Alpha")
    let beta = remoteCatalogItem(.KAVITA, "b", "Beta")
    let dao = FakeRemoteCatalogDao(items: [alpha, beta])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    #expect(try await repository.getItemById(itemId: alpha.id)?.title == "Alpha")
    #expect(try await repository.getItemById(itemId: "kavita:item:missing") == nil)
    #expect(
      Set(
        try await repository.getItemsByIds(itemIds: [alpha.id, beta.id, "kavita:item:missing"]).map(
          \.title)) == ["Alpha", "Beta"])
    #expect(try await repository.getItemsByIds(itemIds: []).isEmpty)
  }

  @Test("getSeriesMemberItems resolves a series from a container or an issue")
  func getSeriesMemberItemsResolvesASeriesFromAContainerOrAnIssue() async throws {
    // Kotlin's fake inherits replacement and member derivation from RemoteCatalogDao.
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await repository.replaceSourceCatalog(
      sourceType: .KAVITA,
      libraries: [remoteCatalogLibrary(.KAVITA, "library", "Library")],
      items: [
        remoteCatalogItem(.KAVITA, "1", "Issue 1"), remoteCatalogItem(.KAVITA, "2", "Issue 2"),
      ])
    let libraryId = SourceType.KAVITA.remoteLibraryId("library")
    let seriesKey = "\(libraryId)::series"
    let expected: Set<String> = [
      SourceType.KAVITA.remoteItemId("1"), SourceType.KAVITA.remoteItemId("2"),
    ]
    let container = ReadableItem(
      id: (try seriesContainerId(sourceType: .KAVITA, seriesKey: seriesKey)), sourceType: .KAVITA,
      libraryId: libraryId, remoteId: seriesKey, title: "Series", format: .CBZ, kind: .COMIC)
    #expect(Set(try await repository.getSeriesMemberItems(item: container).map(\.id)) == expected)
    let issue = ReadableItem(
      id: SourceType.KAVITA.remoteItemId("1"), sourceType: .KAVITA,
      libraryId: libraryId, remoteFileType: "series", title: "Issue 1", format: .CBZ, kind: .COMIC)
    #expect(Set(try await repository.getSeriesMemberItems(item: issue).map(\.id)) == expected)
    let standalone = ReadableItem(
      id: "kavita:item:solo", sourceType: .KAVITA,
      libraryId: libraryId, title: "Solo", format: .EPUB, kind: .BOOK)
    #expect(try await repository.getSeriesMemberItems(item: standalone).isEmpty)
  }

  @Test("room remote catalog repository chunks large source catalog delta deletes")
  func roomRemoteCatalogRepositoryChunksLargeSourceCatalogDeltaDeletes() async throws {
    let dao = RemoteCatalogDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let items = (1...1200).map { index in
      remoteCatalogItem(.KAVITA, "\(index)", "Item \(index)").copy { $0.id = "item-\(index)" }
    }
    let groups = (1...1200).map {
      RemoteCatalogSyncGroupEntity(
        sourceType: "KAVITA", groupId: "group-\($0)",
        libraryId: nil, fingerprint: "\($0)", updatedAtEpochMillis: 1000)
    }
    let kept = remoteCatalogItem(.KAVITA, "keep", "Keep")
    let other = remoteCatalogItem(.GRIMMORY, "other", "Other")
    let keptGroup = RemoteCatalogSyncGroupEntity(
      sourceType: "KAVITA", groupId: "keep", libraryId: nil,
      fingerprint: "keep", updatedAtEpochMillis: 1000)
    let otherGroup = groups[0].copy { $0.sourceType = "GRIMMORY" }
    try await dao.insertOrReplaceItems(items: items + [kept, other])
    try await dao.insertOrReplaceCatalogSyncGroups(groups: groups + [keptGroup, otherGroup])
    let deleteBatches = Recorder<[[Int]]>([[], []])
    try await dao.database.write { db in
      db.trace { event in
        guard case .statement(let statement) = event else { return }
        if statement.sql.hasPrefix("DELETE FROM readable_items WHERE sourceType")
          && statement.sql.contains(":itemIds_")
        {
          deleteBatches.update {
            $0[0].append(statement.sql.components(separatedBy: ":itemIds_").count - 1)
          }
        }
        if statement.sql.hasPrefix("DELETE FROM remote_catalog_sync_groups WHERE sourceType")
          && statement.sql.contains(":groupIds_")
        {
          deleteBatches.update {
            $0[1].append(statement.sql.components(separatedBy: ":groupIds_").count - 1)
          }
        }
      }
    }
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    try await repository.applySourceCatalogDelta(
      delta: RemoteCatalogDelta(
        sourceType: .KAVITA, libraries: [], upsertItems: [],
        removeItemIds: ModelStringSet(items.map(\.id)),
        removeSyncGroupIds: ModelStringSet(groups.map(\.groupId))))
    #expect(deleteBatches.value == [[900, 300], [900, 300]])
    #expect(try await dao.getItems() == [kept, other])
    #expect(try await dao.getCatalogSyncGroupsForSourceType(sourceType: "KAVITA") == [keptGroup])
    #expect(try await dao.getCatalogSyncGroupsForSourceType(sourceType: "GRIMMORY") == [otherGroup])
  }

  @Test("stored source catalog gives the source's rows in full for a refresh to compare with")
  func storedSourceCatalogGivesTheSourcesRowsInFullForARefreshToCompareWith() async throws {
    let description = String(repeating: "A", count: 2000)
    let book = remoteCatalogItem(.GRIMMORY, "book-1", "Book 1").copy {
      $0.description = description
    }
    let issue = remoteCatalogItem(.KAVITA, "issue-1", "Issue 1")
    let dao = FakeRemoteCatalogDao(
      libraries: [
        remoteCatalogLibrary(.GRIMMORY, "books", "Books"),
        remoteCatalogLibrary(.KAVITA, "comics", "Comics"),
      ], items: [book, issue])
    let repository = DatabaseRemoteCatalogRepository(remoteCatalogDao: dao)
    let stored = try #require(try await repository.getStoredSourceCatalog(sourceType: .GRIMMORY))
    #expect(stored.libraries.map(\.id) == [SourceType.GRIMMORY.remoteLibraryId("books")])
    #expect(stored.items == [book])
    #expect(stored.items.first?.description == description)
  }
}

func remoteCatalogLibrary(_ source: SourceType, _ remoteId: String, _ title: String)
  -> LibraryEntity
{
  LibraryEntity(
    id: source.remoteLibraryId(remoteId), sourceType: source.rawValue, title: title,
    remoteId: remoteId, contentType: "COMICS")
}
func remoteCatalogItem(_ source: SourceType, _ remoteId: String, _ title: String)
  -> ReadableItemEntity
{
  ReadableItemEntity(
    id: source.remoteItemId(remoteId), sourceType: source.rawValue,
    libraryId: source.remoteLibraryId("library"), remoteId: remoteId, isLocalImport: false,
    remoteFileId: remoteId, remoteFileType: "series", title: title, format: "CBZ", kind: "COMIC",
    pageCount: 24, coverUrl: nil, description: nil, addedAtEpochMillis: nil, bookAuthor: nil,
    bookAuthorsJson: nil, bookSeriesName: nil, bookPublishersJson: nil, bookGenresJson: nil,
    bookTagsJson: nil, bookLanguagesJson: nil, comicSeries: nil, comicIssueTitle: nil,
    comicVolume: nil, comicIssueNumber: nil, comicPublishersJson: nil, comicGenresJson: nil,
    comicTagsJson: nil, comicLanguagesJson: nil, updatedAtEpochMillis: 1000)
}

func waitForCatalog(
  _ repository: DatabaseRemoteCatalogRepository, libraries: [Library], items: [ReadableItem]
) async throws {
  for try await value in repository.observeLibraries() { if value == libraries { break } }
  for try await value in repository.observeItems() { if value == items { break } }
}

/// The Kotlin fake's bounded reads preserve storage order, not request-id order. Transactions are
/// exercised on the real DAO in the four ported tests which inherit Kotlin transaction methods.
final class FakeRemoteCatalogDao: RemoteCatalogStore {
  struct State: Sendable {
    var libraries: [LibraryEntity]
    var items: [ReadableItemEntity]
    var libraryObservations = 0
    var itemObservations = 0
    var getLibrariesCalls = 0
    var getLibraryItemsCalls = 0
    var getLibraryItemsForSourceTypeCalls: [String] = []
    var getLibraryItemsByIdsCalls: [[String]] = []
    var memberCalls: [String] = []
    var memberIds: ModelStringMap<[String]> = [:]
    var librariesFailure: (any Error)?
    var itemsFailure: (any Error)?
    var beforeLibraries: (@Sendable () async throws -> Void)?
    var beforeItems: (@Sendable () async throws -> Void)?
    var beforeIds: (@Sendable () async throws -> Void)?
    var observeLibrariesFailure: (any Error)?
    var observeItemsFailure: (any Error)?
  }
  let state: Recorder<State>
  let observedLibrariesState: RepositoryStateFlow<[LibraryEntity]>
  let observedItemsState: RepositoryStateFlow<[ReadableItemLibraryEntity]>
  init(
    libraries: [LibraryEntity] = [], items: [ReadableItemEntity] = [],
    getItemsFailure: (any Error)? = nil,
    observedLibraries: [LibraryEntity]? = nil, observedItems: [ReadableItemEntity]? = nil
  ) {
    state = Recorder(State(libraries: libraries, items: items, itemsFailure: getItemsFailure))
    observedLibrariesState = RepositoryStateFlow(observedLibraries ?? libraries)
    observedItemsState = RepositoryStateFlow(
      (observedItems ?? items).map { $0.toCatalogTestLibraryEntity() })
  }
  func getLibraries() async throws -> [LibraryEntity] {
    let snapshot = state.update {
      $0.getLibrariesCalls += 1
      return $0
    }
    try await snapshot.beforeLibraries?()
    if let error = snapshot.librariesFailure { throw error }
    return snapshot.libraries
  }
  func getLibraryItems() async throws -> [ReadableItemLibraryEntity] {
    let snapshot = state.update {
      $0.getLibraryItemsCalls += 1
      return $0
    }
    try await snapshot.beforeItems?()
    if let error = snapshot.itemsFailure { throw error }
    return snapshot.items.map { $0.toCatalogTestLibraryEntity() }
  }
  func observeLibraries() -> ModelFlow<[LibraryEntity]> {
    state.update { $0.libraryObservations += 1 }
    if let error = state.value.observeLibrariesFailure {
      return ModelFlow { AsyncThrowingStream { $0.finish(throwing: error) } }
    }
    return observedLibrariesState.flow
  }
  func observeLibraryItems() -> ModelFlow<[ReadableItemLibraryEntity]> {
    state.update { $0.itemObservations += 1 }
    if let error = state.value.observeItemsFailure {
      return ModelFlow { AsyncThrowingStream { $0.finish(throwing: error) } }
    }
    return observedItemsState.flow
  }
  func getLibraryItemsForSourceType(sourceType: String) async throws -> [ReadableItemLibraryEntity]
  {
    state.update { $0.getLibraryItemsForSourceTypeCalls.append(sourceType) }
    return state.value.items.filter { textEquals($0.sourceType, sourceType) }.map {
      $0.toCatalogTestLibraryEntity()
    }
  }
  func getItemsForSourceType(sourceType: String) async throws -> [ReadableItemEntity] {
    state.value.items.filter { textEquals($0.sourceType, sourceType) }
  }
  func getLibraryItemsByIds(itemIds: [String]) async throws -> [ReadableItemLibraryEntity] {
    let snapshot = state.update {
      $0.getLibraryItemsByIdsCalls.append(itemIds)
      return $0
    }
    try await snapshot.beforeIds?()
    let requested = ModelStringSet(itemIds)
    return snapshot.items.filter { requested.contains($0.id) }.map {
      $0.toCatalogTestLibraryEntity()
    }
  }
  func getLibraryItemById(itemId: String) async throws -> ReadableItemLibraryEntity? {
    state.value.items.first { textEquals($0.id, itemId) }?.toCatalogTestLibraryEntity()
  }
  func getShelvesInputItems(sourceType: String) async throws -> [ReadableItemLibraryEntity] {
    state.value.items.filter { textEquals($0.sourceType, sourceType) }.map {
      $0.toCatalogTestLibraryEntity()
    }
  }
  func getMemberItemIds(rootId: String) async throws -> [String] {
    state.update {
      $0.memberCalls.append(rootId)
      return $0.memberIds[rootId] ?? []
    }
  }
  func getMemberBadgeProjectionsForRoots(sourceType: String, rootIds: [String]) async throws
    -> [LibraryMemberBadgeProjection]
  { [] }
  func getCatalogSyncGroupsForSourceType(sourceType: String) async throws
    -> [RemoteCatalogSyncGroupEntity]
  { [] }
  func getCachedLibraries(sourceType: String, baseUrl: String, username: String) async throws
    -> [RemoteLibraryCacheEntity]
  { [] }
  func replaceCachedLibraries(
    sourceType: String, baseUrl: String, username: String, entries: [RemoteLibraryCacheEntity]
  ) async throws {
    throw TestError("transaction tested against real DAO")
  }
  func replaceSourceCatalog(
    sourceType: String, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {
    throw TestError("transaction tested against real DAO")
  }
  func applySourceCatalogDelta(
    sourceType: String, libraries: [LibraryEntity], upsertItems: [ReadableItemEntity],
    removeItemIds: [String], syncGroups: [RemoteCatalogSyncGroupEntity],
    removeSyncGroupIds: [String]
  ) async throws {
    throw TestError("transaction tested against real DAO")
  }
  func pagingGridRootsByTitle(sourceType: String) async throws -> LibraryGridPagingSource {
    throw TestError("paging not used in FakeRemoteCatalogDao")
  }
  func pagingGridRootsByAuthor(sourceType: String) async throws -> LibraryGridPagingSource {
    throw TestError("paging not used in FakeRemoteCatalogDao")
  }
  func pagingGridRootsBySeries(sourceType: String) async throws -> LibraryGridPagingSource {
    throw TestError("paging not used in FakeRemoteCatalogDao")
  }
  func pagingGridRootsByDateAdded(sourceType: String) async throws -> LibraryGridPagingSource {
    throw TestError("paging not used in FakeRemoteCatalogDao")
  }
  func pagingGridRootsByLastRead(sourceType: String) async throws -> LibraryGridPagingSource {
    throw TestError("paging not used in FakeRemoteCatalogDao")
  }
  func pagingGridRootsFiltered(
    sourceType: String, sortMode: LibrarySortMode, filters: LibraryFilterState
  ) async throws -> LibraryGridPagingSource {
    throw TestError("paging not used in FakeRemoteCatalogDao")
  }
  func observeTitleAlphabetBuckets(sourceType: String) -> ModelFlow<[LibraryAlphabetBucket]> {
    constantFlow([])
  }
  func observeAuthorAlphabetBuckets(sourceType: String) -> ModelFlow<[LibraryAlphabetBucket]> {
    constantFlow([])
  }
  func observeSeriesAlphabetBuckets(sourceType: String) -> ModelFlow<[LibraryAlphabetBucket]> {
    constantFlow([])
  }
  func getGridRootIdsByTitle(sourceType: String, limit: Int) async throws -> [String] { [] }
  func getGridRootIdsByDateAdded(sourceType: String, limit: Int) async throws -> [String] { [] }
  func getGridRootIdsByLastRead(sourceType: String, limit: Int) async throws -> [String] { [] }
  func rebuildAllGridRootsIfEmpty() async throws {}
}

extension ReadableItemEntity {
  func toCatalogTestLibraryEntity() -> ReadableItemLibraryEntity {
    ReadableItemLibraryEntity(
      id: id,
      sourceType: sourceType,
      libraryId: libraryId,
      remoteId: remoteId,
      isLocalImport: isLocalImport,
      remoteFileId: remoteFileId,
      remoteFileType: remoteFileType,
      title: title,
      format: format,
      kind: kind,
      pageCount: pageCount,
      coverUrl: coverUrl,
      seriesCoverUrl: seriesCoverUrl,
      description: description.map { String(decoding: $0.utf16.prefix(512), as: UTF16.self) },
      addedAtEpochMillis: addedAtEpochMillis,
      publishedYear: publishedYear,
      bookAuthor: bookAuthor,
      bookAuthorsJson: bookAuthorsJson,
      bookSeriesName: bookSeriesName,
      bookPublishersJson: bookPublishersJson,
      bookGenresJson: bookGenresJson,
      bookTagsJson: bookTagsJson,
      bookLanguagesJson: bookLanguagesJson,
      bookMoodsJson: bookMoodsJson,
      comicSeries: comicSeries,
      comicIssueTitle: comicIssueTitle,
      comicVolume: comicVolume,
      comicIssueNumber: comicIssueNumber,
      comicWritersJson: comicWritersJson,
      comicPencillersJson: comicPencillersJson,
      comicPublishersJson: comicPublishersJson,
      comicGenresJson: comicGenresJson,
      comicTagsJson: comicTagsJson,
      comicLanguagesJson: comicLanguagesJson,
      comicLocationsJson: comicLocationsJson)
  }
}
