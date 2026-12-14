import CoreModel
import DataLocal
import FeatureDownloads
import FeatureLibrary
import FeatureReaderCore
import FeatureSettings

public struct RemoteItemLocalState: Hashable, Sendable {
  public let downloadedItemIds: ModelStringSet
  public let locallyAvailableItemIds: ModelStringSet
  public let knownSourceLibraryScopeIds: ModelStringSet
  public init(
    downloadedItemIds: ModelStringSet, locallyAvailableItemIds: ModelStringSet,
    knownSourceLibraryScopeIds: ModelStringSet = []
  ) {
    self.downloadedItemIds = downloadedItemIds
    self.locallyAvailableItemIds = locallyAvailableItemIds
    self.knownSourceLibraryScopeIds = knownSourceLibraryScopeIds
  }
}

public struct AppLibraryStateAssembler: Sendable {
  private let localDocumentRepository: any LocalDocumentDataSource
  private let remoteDownloadDataSources: [any RemoteItemDownloadDataSource]
  private let remoteItemLocalStateCache: any RemoteItemLocalStateCache
  public init(
    localDocumentRepository: any LocalDocumentDataSource,
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    remoteItemLocalStateCache: any RemoteItemLocalStateCache = EmptyRemoteItemLocalStateCache()
  ) {
    self.localDocumentRepository = localDocumentRepository
    self.remoteDownloadDataSources = remoteDownloadDataSources
    self.remoteItemLocalStateCache = remoteItemLocalStateCache
  }

  public func buildProgressSummaries(
    items: [ReadableItem], progressByItemId: ModelStringMap<ReaderProgressSnapshot>,
    sessionByItemId: ModelStringMap<ReaderSessionSnapshot>
  ) throws -> ModelStringMap<ItemProgressSummary> {
    try AppCore.buildProgressSummaries(
      items: items, progressByItemId: progressByItemId, sessionByItemId: sessionByItemId,
      localPageCountProvider: localDocumentRepository.getPageCount)
  }

  func summaries(_ items: [ReadableItem], from store: any ReaderSessionStore) throws
    -> ModelStringMap<
      ItemProgressSummary
    >
  {
    try buildProgressSummaries(
      items: items, progressByItemId: store.progressByItemIdFlow.value,
      sessionByItemId: store.sessionByItemIdFlow.value)
  }

  public func loadRemoteItemLocalState(items: [ReadableItem]) async throws -> RemoteItemLocalState {
    let result = try await computeRemoteItemLocalState(items: items)
    try Task.checkCancellation()
    remoteItemLocalStateCache.store(items: items, state: result)
    return result
  }

  /// Window scans must never overwrite a whole library's cache entry.
  public func computeRemoteItemLocalState(items: [ReadableItem]) async throws
    -> RemoteItemLocalState
  {
    var ids = ModelStringSet()
    for source in remoteDownloadDataSources {
      try Task.checkCancellation()
      for id in try await source.storedDocumentItemIds(items: items) { ids.insert(id) }
    }
    try Task.checkCancellation()
    var available = ids
    for item in items
    where ids.contains(item.id)
      && remoteDownloadDataSources.downloadDataSourceFor(item: item) != nil
    {
      if let key = item.seriesGroupKey() {
        available.insert(try seriesContainerId(sourceType: item.sourceType, seriesKey: key))
      }
    }
    return RemoteItemLocalState(
      downloadedItemIds: ids, locallyAvailableItemIds: available,
      knownSourceLibraryScopeIds: items.remoteItemLocalStateSourceLibraryScopeIds())
  }

  public func loadCachedRemoteItemLocalState(items: [ReadableItem]) -> RemoteItemLocalState? {
    remoteItemLocalStateCache.load(items: items)
  }

  public func buildInitialSnapshot(
    libraries: [Library], catalogItems: [ReadableItem], importedItems: [ReadableItem],
    progressByItemId: ModelStringMap<ReaderProgressSnapshot>,
    sessionByItemId: ModelStringMap<ReaderSessionSnapshot>,
    isRemoteCatalogHydrated: Bool, isLocalCatalogHydrated: Bool, themeMode: ThemeMode
  ) throws -> AppCatalogSnapshot {
    let items = catalogItems + importedItems
    return try assembleSnapshot(
      libraries: libraries, catalogItems: catalogItems, items: items,
      local: loadCachedRemoteItemLocalState(items: items),
      progress: progressByItemId, sessions: sessionByItemId, remoteReady: isRemoteCatalogHydrated,
      localReady: isLocalCatalogHydrated, theme: themeMode)
  }

  public func buildSnapshot(
    libraries: [Library], catalogItems: [ReadableItem], importedItems: [ReadableItem],
    progressByItemId: ModelStringMap<ReaderProgressSnapshot>,
    sessionByItemId: ModelStringMap<ReaderSessionSnapshot>,
    isRemoteCatalogHydrated: Bool, isLocalCatalogHydrated: Bool, themeMode: ThemeMode,
    includeRemoteItemLocalState: Bool = false
  ) async throws -> AppCatalogSnapshot {
    let items = catalogItems + importedItems
    let local =
      includeRemoteItemLocalState
      ? try await loadRemoteItemLocalState(items: items)
      : loadCachedRemoteItemLocalState(items: items)
    return try assembleSnapshot(
      libraries: libraries, catalogItems: catalogItems, items: items, local: local,
      progress: progressByItemId, sessions: sessionByItemId, remoteReady: isRemoteCatalogHydrated,
      localReady: isLocalCatalogHydrated, theme: themeMode)
  }

  private func assembleSnapshot(
    libraries: [Library], catalogItems: [ReadableItem], items: [ReadableItem],
    local: RemoteItemLocalState?,
    progress: ModelStringMap<ReaderProgressSnapshot>,
    sessions: ModelStringMap<ReaderSessionSnapshot>,
    remoteReady: Bool, localReady: Bool, theme: ThemeMode
  ) throws -> AppCatalogSnapshot {
    var hydrated = ModelOrderedSet(SourceType.allCases.filter { remoteReady && $0 != .LOCAL })
    if localReady { hydrated.insert(.LOCAL) }
    let known = local?.knownSourceLibraryScopeIds ?? []
    return AppCatalogSnapshot(
      libraries: libraries, catalogItems: catalogItems, items: items,
      downloadedRemoteItemIds: local?.downloadedItemIds ?? [],
      locallyAvailableRemoteItemIds: local?.locallyAvailableItemIds ?? [],
      includesRemoteItemLocalState: !known.isEmpty,
      remoteItemLocalStateKnownSourceLibraryScopeIds: known,
      progressByItemId: try buildProgressSummaries(
        items: items, progressByItemId: progress, sessionByItemId: sessions),
      hydratedSources: hydrated, themeMode: theme)
  }
}
