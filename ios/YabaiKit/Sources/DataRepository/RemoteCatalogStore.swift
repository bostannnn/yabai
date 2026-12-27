import CoreDatabase
import CoreModel

/// The DAO operations used by the catalog repository. Associated sequence types preserve the DAO's
/// native observation signatures while letting tests supply in-memory flows.
public protocol RemoteCatalogStore: Sendable {
  associatedtype LibrariesObservation: AsyncSequence & Sendable
  where LibrariesObservation.Element == [LibraryEntity]
  associatedtype ItemsObservation: AsyncSequence & Sendable
  where ItemsObservation.Element == [ReadableItemLibraryEntity]
  associatedtype AlphabetObservation: AsyncSequence & Sendable
  where AlphabetObservation.Element == [LibraryAlphabetBucket]

  func getLibraries() async throws -> [LibraryEntity]
  func observeLibraries() -> LibrariesObservation
  func getLibraryItems() async throws -> [ReadableItemLibraryEntity]
  func observeLibraryItems() -> ItemsObservation
  func getLibraryItemsForSourceType(sourceType: String) async throws -> [ReadableItemLibraryEntity]
  func getItemsForSourceType(sourceType: String) async throws -> [ReadableItemEntity]
  func getLibraryItemById(itemId: String) async throws -> ReadableItemLibraryEntity?
  func getLibraryItemsByIds(itemIds: [String]) async throws -> [ReadableItemLibraryEntity]
  func getShelvesInputItems(sourceType: String) async throws -> [ReadableItemLibraryEntity]
  func getMemberItemIds(rootId: String) async throws -> [String]
  func getMemberBadgeProjectionsForRoots(sourceType: String, rootIds: [String]) async throws
    -> [LibraryMemberBadgeProjection]
  func getCatalogSyncGroupsForSourceType(sourceType: String) async throws
    -> [RemoteCatalogSyncGroupEntity]
  func getCachedLibraries(sourceType: String, baseUrl: String, username: String) async throws
    -> [RemoteLibraryCacheEntity]
  func replaceCachedLibraries(
    sourceType: String, baseUrl: String, username: String, entries: [RemoteLibraryCacheEntity]
  ) async throws
  func replaceSourceCatalog(
    sourceType: String, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws
  func applySourceCatalogDelta(
    sourceType: String, libraries: [LibraryEntity], upsertItems: [ReadableItemEntity],
    removeItemIds: [String], syncGroups: [RemoteCatalogSyncGroupEntity],
    removeSyncGroupIds: [String]
  ) async throws
  func pagingGridRootsByTitle(sourceType: String) async throws -> LibraryGridPagingSource
  func pagingGridRootsByAuthor(sourceType: String) async throws -> LibraryGridPagingSource
  func pagingGridRootsBySeries(sourceType: String) async throws -> LibraryGridPagingSource
  func pagingGridRootsByDateAdded(sourceType: String) async throws -> LibraryGridPagingSource
  func pagingGridRootsByLastRead(sourceType: String) async throws -> LibraryGridPagingSource
  func pagingGridRootsFiltered(
    sourceType: String, sortMode: LibrarySortMode, filters: LibraryFilterState
  ) async throws -> LibraryGridPagingSource
  func observeTitleAlphabetBuckets(sourceType: String) -> AlphabetObservation
  func observeAuthorAlphabetBuckets(sourceType: String) -> AlphabetObservation
  func observeSeriesAlphabetBuckets(sourceType: String) -> AlphabetObservation
  func getGridRootIdsByTitle(sourceType: String, limit: Int) async throws -> [String]
  func getGridRootIdsByDateAdded(sourceType: String, limit: Int) async throws -> [String]
  func getGridRootIdsByLastRead(sourceType: String, limit: Int) async throws -> [String]
  func rebuildAllGridRootsIfEmpty() async throws
}

extension RemoteCatalogDao: RemoteCatalogStore {
  public func pagingGridRootsFiltered(
    sourceType: String, sortMode: LibrarySortMode, filters: LibraryFilterState
  ) async throws -> LibraryGridPagingSource {
    let query = try await buildFilteredGridRootsQuery(sourceType: sourceType, sortMode: sortMode, filters: filters)
    return try await pagingGridRootsFiltered(query: query)
  }
}
