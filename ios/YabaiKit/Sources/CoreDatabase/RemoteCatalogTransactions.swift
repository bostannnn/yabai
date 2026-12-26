import CoreModel
import GRDB

extension RemoteCatalogDao {
  public func pagingGridRootsFiltered(query: DatabaseQuery) async throws -> LibraryGridPagingSource
  {
    LibraryGridPagingSource(
      database: database, query: query,
      observedTables: [
        "library_grid_roots", "library_root_facets", "library_root_members", "reading_progress",
      ])
  }

  public func rebuildGridRootsForSourceType(sourceType: String) async throws {
    try await database.write { db in
      try Self.rebuildGridRootsForSourceType(db, sourceType: sourceType)
    }
  }
  static func rebuildGridRootsForSourceType(_ db: Database, sourceType: String) throws {
    try deleteGridRootsForSourceType(db, sourceType: sourceType)
    try deleteRootFacetsForSourceType(db, sourceType: sourceType)
    try deleteRootMembersForSourceType(db, sourceType: sourceType)
    guard let source = SourceType(rawValue: sourceType) else { return }
    let items = try getLibraryItemsForSourceType(db, sourceType: sourceType).compactMap { $0.toDomainOrNull() }
    try persistDerivedRoots(db, source: source, items: items)
  }

  public func rebuildGridRootsForLibraries(sourceType: String, libraryIds: ModelStringSet)
    async throws
  {
    try await database.write { db in
      try Self.rebuildGridRootsForLibraries(db, sourceType: sourceType, libraryIds: libraryIds)
    }
  }
  static func rebuildGridRootsForLibraries(
    _ db: Database, sourceType: String, libraryIds: ModelStringSet
  ) throws {
    guard let source = SourceType(rawValue: sourceType) else { return }
    for libraryId in libraryIds {
      try deleteGridRootsForLibrary(db, libraryId: libraryId)
      try deleteRootFacetsForLibrary(db, libraryId: libraryId)
      try deleteRootMembersForLibrary(db, libraryId: libraryId)
      let items = try getLibraryItemsForLibrary(db, libraryId: libraryId).compactMap { $0.toDomainOrNull() }
      try persistDerivedRoots(db, source: source, items: items)
    }
  }
  private static func persistDerivedRoots(_ db: Database, source: SourceType, items: [ReadableItem])
    throws
  {
    let gridRoots = try deriveGridRootsWithMembers(sourceType: source, sourceItems: items)
    if !gridRoots.isEmpty {
      let roots = gridRoots.map(\.root)
      try insertOrReplaceGridRoots(db, roots: roots.map { $0.toGridRootEntity() })
      try insertOrReplaceRootFacets(db, facets: roots.flatMap { $0.toRootFacetEntities() })
      try insertOrReplaceRootMembers(db, members: gridRoots.flatMap { $0.toMemberEntities() })
    }
  }
  public func rebuildAllGridRootsIfEmpty() async throws {
    try await database.write { db in
      if try Self.countGridRoots(db) > 0 { return }
      for source in SourceType.allCases {
        try Self.rebuildGridRootsForSourceType(db, sourceType: source.rawValue)
      }
    }
  }
  // Check the persisted tables inside the same writer transaction as the inserts.
  // The repository's observed snapshot is still empty at startup, even on a relaunch.
  package func insertCatalogIfEmpty(
    sources: [SourceType], updatedAt: Int64,
    makeCatalog: @escaping @Sendable (SourceType) throws -> (
      libraries: [Library], items: [ReadableItem], progress: [ReadingProgressEntity]
    )
  ) async throws -> Bool {
    try await database.write { db in
      guard try ReadableItemEntity.all().isEmpty(db), try !ImportedComicArchiveDao.hasAny(db)
      else { return false }
      for source in sources {
        try Task.checkCancellation()
        let catalog = try makeCatalog(source)
        for library in catalog.libraries { try library.toEntity().insert(db) }
        try Self.insertOrReplaceItems(
          db, items: catalog.items.map { $0.toEntity(updatedAtEpochMillis: updatedAt) })
        for row in catalog.progress { try row.insert(db) }
        try Self.persistDerivedRoots(db, source: source, items: catalog.items)
      }
      try Task.checkCancellation()
      return true
    }
  }

  public func replaceSourceCatalog(
    sourceType: String, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity] = []
  ) async throws {
    try await database.write { db in
      try Self.deleteItemsForSourceType(db, sourceType: sourceType)
      try Self.deleteLibrariesForSourceType(db, sourceType: sourceType)
      try Self.deleteCatalogSyncGroupsForSourceType(db, sourceType: sourceType)
      try Self.insertOrReplaceLibraries(db, libraries: libraries)
      try Self.insertOrReplaceItems(db, items: items)
      if !syncGroups.isEmpty { try Self.insertOrReplaceCatalogSyncGroups(db, groups: syncGroups) }
      try Self.rebuildGridRootsForSourceType(db, sourceType: sourceType)
    }
  }
  public func applySourceCatalogDelta(
    sourceType: String, libraries: [LibraryEntity], upsertItems: [ReadableItemEntity],
    removeItemIds: [String] = [], syncGroups: [RemoteCatalogSyncGroupEntity] = [],
    removeSyncGroupIds: [String] = []
  ) async throws {
    try await database.write { db in
      var affected = ModelStringSet()
      let preImageIds = upsertItems.map(\.id) + removeItemIds
      for chunk in chunks(preImageIds) {
        for item in try Self.getLibraryItemsByIds(db, itemIds: chunk) {
          affected.insert(item.libraryId)
        }
      }
      for item in upsertItems { affected.insert(item.libraryId) }
      try Self.deleteLibrariesForSourceType(db, sourceType: sourceType)
      try Self.insertOrReplaceLibraries(db, libraries: libraries)
      for chunk in chunks(removeItemIds) {
        try Self.deleteItemsForSourceTypeByIds(db, sourceType: sourceType, itemIds: chunk)
      }
      if !upsertItems.isEmpty { try Self.insertOrReplaceItems(db, items: upsertItems) }
      for chunk in chunks(removeSyncGroupIds) {
        try Self.deleteCatalogSyncGroupsForSourceTypeByIds(
          db, sourceType: sourceType, groupIds: chunk)
      }
      if !syncGroups.isEmpty { try Self.insertOrReplaceCatalogSyncGroups(db, groups: syncGroups) }
      if !affected.isEmpty {
        try Self.rebuildGridRootsForLibraries(db, sourceType: sourceType, libraryIds: affected)
      }
    }
  }
  public func replaceCachedLibraries(
    sourceType: String, baseUrl: String, username: String,
    entries: [RemoteLibraryCacheEntity]
  ) async throws {
    try await database.write { db in
      try Self.deleteCachedLibraries(
        db, sourceType: sourceType, baseUrl: baseUrl, username: username)
      if !entries.isEmpty { try Self.insertOrReplaceCachedLibraries(db, entries: entries) }
    }
  }
}

private func chunks(_ values: [String]) -> [[String]] {
  stride(from: 0, to: values.count, by: 900).map { Array(values[$0..<min($0 + 900, values.count)]) }
}
