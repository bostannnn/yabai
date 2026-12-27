import CoreDatabase
import CoreModel
import Synchronization
import os

public protocol RemoteCatalogReadiness: Sendable {
  var isHydratedFlow: RepositoryStateFlow<Bool> { get }
}

/// Bounded SQL lookups for readers, selection, covers and downloads.
public protocol ReadableItemLookup: Sendable {
  func getItemById(itemId: String) async throws -> ReadableItem?
  func getItemsByIds(itemIds: [String]) async throws -> [ReadableItem]
  func getSeriesMemberItems(item: ReadableItem) async throws -> [ReadableItem]
  func getMemberItemsForRoots(source: SourceType, rootIds: [String]) async throws -> [ReadableItem]
}

/// Progressed items and their series siblings, without scanning the in-memory catalog.
public protocol LibraryShelvesInputSource: Sendable {
  func shelvesInputItems(source: SourceType) async throws -> [ReadableItem]
}
public protocol RemoteCatalogHydrator: Sendable {
  func hydrate() async throws
}
public protocol StartupRemoteCatalogCacheSeeder: Sendable {
  func seedForStartupSource(sourceType: SourceType) async throws
}
public protocol ColdStartCatalogSeeder: Sendable {
  func seedItemsByIds(sourceType: SourceType, orderedItemIds: [String]) async throws
}
public protocol RemoteLibraryCacheStore: Sendable {
  func getCachedLibraries(sourceType: SourceType, baseUrl: String, username: String) async throws
    -> [Library]
  func replaceCachedLibraries(
    sourceType: SourceType, baseUrl: String, username: String, libraries: [Library]
  ) async throws
}

/// Port of Kotlin RoomRemoteCatalogRepository; iOS uses GRDB, not Room.
public final class DatabaseRemoteCatalogRepository: LibraryRepository, ReadableItemRepository,
  RemoteCatalogWriter, RemoteCatalogReadiness, RemoteCatalogHydrator,
  StartupRemoteCatalogCacheSeeder, ColdStartCatalogSeeder, LibraryGridPager, ReadableItemLookup,
  LibraryShelvesInputSource, RemoteLibraryCacheStore
{
  private let remoteCatalogDao: any RemoteCatalogStore
  private let librariesState = RepositoryStateFlow<[Library]>([])
  private let itemsState = RepositoryStateFlow<[ReadableItem]>([])
  private let hydrationMutex = AsyncMutex()
  private enum InitialRead { case idle, waiting, published }
  private let libraryRead = RepositoryStateFlow(InitialRead.idle)
  private let itemRead = RepositoryStateFlow(InitialRead.idle)
  public let isHydratedFlow = RepositoryStateFlow(false)

  private let mapItems: @Sendable ([ReadableItemLibraryEntity]) -> [ReadableItem]

  public convenience init(remoteCatalogDao: any RemoteCatalogStore) {
    self.init(remoteCatalogDao: remoteCatalogDao) { $0.compactMap { $0.toDomainOrNull() } }
  }

  init(remoteCatalogDao: any RemoteCatalogStore,
    mapItems: @escaping @Sendable ([ReadableItemLibraryEntity]) -> [ReadableItem]
  ) {
    self.mapItems = mapItems
    self.remoteCatalogDao = remoteCatalogDao
  }

  /// Run in the application's task scope. Collects both observations until the caller cancels;
  /// cancellation returns normally. A failed collector is logged and ends independently of the other.
  /// Initialization itself performs no work.
  public func observeCatalog() async {
    let observe = catalogObservation()
    await observe()
  }

  /// Register before launching: hydration may otherwise run before the observation task starts.
  package func catalogObservation() -> @Sendable () async -> Void {
    libraryRead.set(.waiting)
    itemRead.set(.waiting)
    return catalogObservation(remoteCatalogDao)
  }

  private func catalogObservation<Store: RemoteCatalogStore>(_ dao: Store) -> @Sendable () async -> Void {
    { [self] in
      await withTaskGroup(of: Void.self) { group in
        group.addTask { [self] in await collectLibraries(dao) }
        group.addTask { [self] in await collectItems(dao) }
      }
    }
  }

  private func collectLibraries<Store: RemoteCatalogStore>(_ dao: Store) async {
    defer { libraryRead.set(.idle) }
    do {
      for try await rows in dao.observeLibraries() {
        try Task.checkCancellation()
        librariesState.set(rows.compactMap { $0.toDomainOrNull() })
        libraryRead.set(.published)
      }
    } catch is CancellationError {
    } catch {
      if !Task.isCancelled { logSeedFailure("Unable to observe remote catalog libraries.", error) }
    }
  }
  private func collectItems<Store: RemoteCatalogStore>(_ dao: Store) async {
    defer { itemRead.set(.idle) }
    do {
      for try await rows in dao.observeLibraryItems() {
        try Task.checkCancellation()
        itemsState.set(mapItems(rows))
        itemRead.set(.published)
      }
    } catch is CancellationError {
    } catch {
      if !Task.isCancelled { logSeedFailure("Unable to observe remote catalog items.", error) }
    }
  }

  // An empty emission also counts. A collector that ends without publishing releases
  // hydration to use the same direct read as a standalone caller.
  private func observed(_ read: RepositoryStateFlow<InitialRead>) async throws -> Bool {
    let result = try await read.first { $0 != .waiting }
    try Task.checkCancellation()
    return result == .published
  }

  public func hydrate() async throws {
    if isHydratedFlow.value { return }
    try await hydrationMutex.withLock { [self] in
      if isHydratedFlow.value { return }
      defer { isHydratedFlow.set(true) }
      if try await !observed(libraryRead) {
        do {
          let libraries = try await remoteCatalogDao.getLibraries().compactMap { $0.toDomainOrNull() }
          try Task.checkCancellation()
          librariesState.set(libraries)
        } catch {
          try rethrowCancellation(error)
          logSeedFailure("Unable to seed remote catalog libraries.", error)
        }
      }
      if try await !observed(itemRead) {
        do {
          let items = mapItems(try await remoteCatalogDao.getLibraryItems())
          try Task.checkCancellation()
          itemsState.set(items)
        } catch {
          try rethrowCancellation(error)
          logSeedFailure("Unable to seed remote catalog items.", error)
        }
      }
    }
  }

  public func seedForStartupSource(sourceType: SourceType) async throws {
    if sourceType == .LOCAL { return }
    do {
      let libraries = try await remoteCatalogDao.getLibraries()
        .filter { textEquals($0.sourceType, sourceType.rawValue) }.compactMap { $0.toDomainOrNull() }
      try Task.checkCancellation()
      librariesState.update { $0 = replaceSource($0, sourceType, libraries, { $0.sourceType }) }
    } catch {
      try rethrowCancellation(error)
      logSeedFailure("Unable to seed startup remote catalog libraries.", error)
    }
    do {
      let items = try await remoteCatalogDao.getLibraryItemsForSourceType(
        sourceType: sourceType.rawValue
      )
      .compactMap { $0.toDomainOrNull() }
      try Task.checkCancellation()
      itemsState.update { $0 = replaceSource($0, sourceType, items, { $0.sourceType }) }
    } catch {
      try rethrowCancellation(error)
      logSeedFailure("Unable to seed startup remote catalog items.", error)
    }
  }

  public func seedItemsByIds(sourceType: SourceType, orderedItemIds: [String]) async throws {
    if sourceType == .LOCAL || orderedItemIds.isEmpty { return }
    if isHydratedFlow.value || itemsState.value.contains(where: { $0.sourceType == sourceType }) {
      return
    }
    do {
      let libraries = try await remoteCatalogDao.getLibraries()
        .filter { textEquals($0.sourceType, sourceType.rawValue) }.compactMap { $0.toDomainOrNull() }
      try Task.checkCancellation()
      librariesState.update { current in
        if !current.contains(where: { $0.sourceType == sourceType }) {
          current = replaceSource(current, sourceType, libraries, { $0.sourceType })
        }
      }
    } catch {
      try rethrowCancellation(error)
      logSeedFailure("Unable to seed cold-start remote catalog libraries.", error)
    }
    do {
      let items = try await remoteCatalogDao.getLibraryItemsByIds(itemIds: orderedItemIds)
        .compactMap { $0.toDomainOrNull() }.filter { $0.sourceType == sourceType }
      try Task.checkCancellation()
      // The full catalog wins if it arrived while the bounded read was suspended.
      itemsState.update { current in
        if !current.contains(where: { $0.sourceType == sourceType }) {
          current = replaceSource(current, sourceType, items, { $0.sourceType })
        }
      }
    } catch {
      try rethrowCancellation(error)
      logSeedFailure("Unable to seed cold-start remote catalog items.", error)
    }
  }

  public func getLibraries() -> [Library] { librariesState.value }
  public func observeLibraries() -> ModelFlow<[Library]> { librariesState.flow }
  public func getItems() -> [ReadableItem] { itemsState.value }
  public func observeItems() -> ModelFlow<[ReadableItem]> { itemsState.flow }

  public func gridRootsPagingData(
    source: SourceType, sortMode: LibrarySortMode, filters: LibraryFilterState
  ) -> LibraryGridRootsPaging {
    LibraryGridRootsPaging(config: LibraryGridPagingConfig(sortMode: sortMode)) {
      [remoteCatalogDao] in
      if !filters.isEmpty {
        return try await remoteCatalogDao.pagingGridRootsFiltered(
          sourceType: source.rawValue, sortMode: sortMode, filters: filters)
      }
      switch sortMode {
      case .DATE_ADDED:
        return try await remoteCatalogDao.pagingGridRootsByDateAdded(sourceType: source.rawValue)
      case .LAST_READ:
        return try await remoteCatalogDao.pagingGridRootsByLastRead(sourceType: source.rawValue)
      case .AUTHOR:
        return try await remoteCatalogDao.pagingGridRootsByAuthor(sourceType: source.rawValue)
      case .SERIES:
        return try await remoteCatalogDao.pagingGridRootsBySeries(sourceType: source.rawValue)
      case .TITLE, .ISSUE_COUNT, .PAGES:
        return try await remoteCatalogDao.pagingGridRootsByTitle(sourceType: source.rawValue)
      }
    }
  }

  public func alphabetSections(source: SourceType, sortMode: LibrarySortMode) -> ModelFlow<
    [LibraryAlphabetSection]
  > {
    alphabetSections(remoteCatalogDao, source: source, sortMode: sortMode)
  }
  private func alphabetSections<Store: RemoteCatalogStore>(
    _ remoteCatalogDao: Store, source: SourceType, sortMode: LibrarySortMode
  ) -> ModelFlow<[LibraryAlphabetSection]> {
    switch sortMode {
    case .TITLE:
      return mapCatalogObservation(
        remoteCatalogDao.observeTitleAlphabetBuckets(sourceType: source.rawValue))
    case .AUTHOR:
      return mapCatalogObservation(
        remoteCatalogDao.observeAuthorAlphabetBuckets(sourceType: source.rawValue))
    case .SERIES:
      return mapCatalogObservation(
        remoteCatalogDao.observeSeriesAlphabetBuckets(sourceType: source.rawValue))
    case .DATE_ADDED, .LAST_READ, .ISSUE_COUNT, .PAGES:
      return ModelFlow {
        AsyncThrowingStream {
          $0.yield([])
          $0.finish()
        }
      }
    }
  }

  public func orderedGridRootIds(source: SourceType, sortMode: LibrarySortMode, limit: Int)
    async throws -> [String]
  {
    switch sortMode {
    case .DATE_ADDED:
      return try await remoteCatalogDao.getGridRootIdsByDateAdded(
        sourceType: source.rawValue, limit: limit)
    case .LAST_READ:
      return try await remoteCatalogDao.getGridRootIdsByLastRead(
        sourceType: source.rawValue, limit: limit)
    default:
      return try await remoteCatalogDao.getGridRootIdsByTitle(
        sourceType: source.rawValue, limit: limit)
    }
  }

  public func rebuildGridRootsIfEmpty() async throws {
    do {
      try await remoteCatalogDao.rebuildAllGridRootsIfEmpty()
      try Task.checkCancellation()
    } catch {
      try rethrowCancellation(error)
      logSeedFailure("Unable to backfill library grid roots.", error)
    }
  }

  public func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem] {
    try await remoteCatalogDao.getLibraryItemsForSourceType(sourceType: sourceType.rawValue).compactMap {
      $0.toDomainOrNull()
    }
  }
  public func getStoredSourceCatalog(sourceType: SourceType) async throws -> StoredRemoteCatalog? {
    let libraries = try await remoteCatalogDao.getLibraries().filter {
      textEquals($0.sourceType, sourceType.rawValue)
    }
    let items = try await remoteCatalogDao.getItemsForSourceType(sourceType: sourceType.rawValue)
    return StoredRemoteCatalog(libraries: libraries, items: items)
  }
  public func getItemById(itemId: String) async throws -> ReadableItem? {
    try await remoteCatalogDao.getLibraryItemById(itemId: itemId)?.toDomainOrNull()
  }
  public func shelvesInputItems(source: SourceType) async throws -> [ReadableItem] {
    try await remoteCatalogDao.getShelvesInputItems(sourceType: source.rawValue).compactMap {
      $0.toDomainOrNull()
    }
  }
  public func getItemsByIds(itemIds: [String]) async throws -> [ReadableItem] {
    var result: [ReadableItem] = []
    for chunk in itemIdChunks(itemIds) {
      result += try await remoteCatalogDao.getLibraryItemsByIds(itemIds: chunk).compactMap {
        $0.toDomainOrNull()
      }
    }
    return result
  }
  public func getSeriesMemberItems(item: ReadableItem) async throws -> [ReadableItem] {
    let containerId =
      item.isSeriesContainer()
      ? item.id : item.seriesContainerIdOrNull()
    guard let containerId else { return [] }
    let ids = try await remoteCatalogDao.getMemberItemIds(rootId: containerId)
    if ids.isEmpty { return [] }
    return try await remoteCatalogDao.getLibraryItemsByIds(itemIds: ids).compactMap { $0.toDomainOrNull() }
  }
  public func getMemberItemsForRoots(source: SourceType, rootIds: [String]) async throws
    -> [ReadableItem]
  {
    var result: [ReadableItem] = []
    for chunk in itemIdChunks(rootIds) {
      result += try await remoteCatalogDao.getMemberBadgeProjectionsForRoots(
        sourceType: source.rawValue, rootIds: chunk
      )
      .compactMap { $0.toDomainOrNull() }
    }
    return distinctBy(result) { textKey($0.id) }
  }
  public func getCatalogSyncGroups(sourceType: SourceType) async throws -> [RemoteCatalogSyncGroup]
  {
    try await remoteCatalogDao.getCatalogSyncGroupsForSourceType(sourceType: sourceType.rawValue)
      .map {
        RemoteCatalogSyncGroup(
          groupId: $0.groupId, libraryId: $0.libraryId, fingerprint: $0.fingerprint)
      }
  }
  public func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {
    try await remoteCatalogDao.replaceSourceCatalog(
      sourceType: sourceType.rawValue, libraries: libraries, items: items, syncGroups: syncGroups)
  }
  public func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws {
    try await remoteCatalogDao.applySourceCatalogDelta(
      sourceType: delta.sourceType.rawValue, libraries: delta.libraries,
      upsertItems: delta.upsertItems,
      removeItemIds: Array(delta.removeItemIds), syncGroups: delta.syncGroups,
      removeSyncGroupIds: Array(delta.removeSyncGroupIds))
  }
  public func getCachedLibraries(sourceType: SourceType, baseUrl: String, username: String)
    async throws -> [Library]
  {
    try await remoteCatalogDao.getCachedLibraries(
      sourceType: sourceType.rawValue, baseUrl: baseUrl, username: username
    )
    .compactMap { $0.toDomainOrNull() }
  }
  public func replaceCachedLibraries(
    sourceType: SourceType, baseUrl: String, username: String, libraries: [Library]
  ) async throws {
    try await remoteCatalogDao.replaceCachedLibraries(
      sourceType: sourceType.rawValue, baseUrl: baseUrl, username: username,
      entries: libraries.map { $0.toRemoteLibraryCacheEntity(baseUrl: baseUrl, username: username) }
    )
  }
}

public final class CompositeCatalogRepository: LibraryRepository, ReadableItemRepository {
  private let sampleCatalogRepository: SampleCatalogRepository
  private let remoteCatalogRepository: DatabaseRemoteCatalogRepository
  public init(
    sampleCatalogRepository: SampleCatalogRepository,
    remoteCatalogRepository: DatabaseRemoteCatalogRepository
  ) {
    self.sampleCatalogRepository = sampleCatalogRepository
    self.remoteCatalogRepository = remoteCatalogRepository
  }
  public func getLibraries() -> [Library] {
    sampleCatalogRepository.getLibraries() + remoteCatalogRepository.getLibraries()
  }
  public func getItems() -> [ReadableItem] {
    sampleCatalogRepository.getItems() + remoteCatalogRepository.getItems()
  }
  public func observeLibraries() -> ModelFlow<[Library]> {
    combineCatalogFlows(
      sampleCatalogRepository.observeLibraries(), remoteCatalogRepository.observeLibraries())
  }
  public func observeItems() -> ModelFlow<[ReadableItem]> {
    combineCatalogFlows(
      sampleCatalogRepository.observeItems(), remoteCatalogRepository.observeItems())
  }
}

// Internal so the combine first-emission rule can be tested with delayed flows; neither concrete
// repository exposes mutations to its initial emission. Each subscriber owns and cancels its tasks.
func combineCatalogFlows<Value: Sendable>(
  _ sample: ModelFlow<[Value]>, _ remote: ModelFlow<[Value]>
) -> ModelFlow<[Value]> {
  ModelFlow {
    AsyncThrowingStream { continuation in
      let latest = Mutex<([Value]?, [Value]?)>((nil, nil))
      let task = Task {
        do {
          try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
              for try await value in sample {
                try Task.checkCancellation()
                latest.withLock {
                  $0.0 = value
                  if let other = $0.1 { continuation.yield(value + other) }
                }
              }
            }
            group.addTask {
              for try await value in remote {
                try Task.checkCancellation()
                latest.withLock {
                  $0.1 = value
                  if let other = $0.0 { continuation.yield(other + value) }
                }
              }
            }
            for try await _ in group {}
            try Task.checkCancellation()
          }
          continuation.finish()
        } catch { continuation.finish(throwing: error) }
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }
}

private func mapCatalogObservation<S: AsyncSequence & Sendable>(_ sequence: S) -> ModelFlow<
  [LibraryAlphabetSection]
>
where S.Element == [LibraryAlphabetBucket] {
  ModelFlow {
    AsyncThrowingStream { continuation in
      let task = Task {
        do {
          for try await buckets in sequence {
            try Task.checkCancellation()
            continuation.yield(assembleLibraryAlphabetSections(buckets))
          }
          continuation.finish()
        } catch { continuation.finish(throwing: error) }
      }
      continuation.onTermination = { _ in task.cancel() }
    }
  }
}

private func logSeedFailure(_ message: String, _ error: any Error) {
  Logger(subsystem: "yabai", category: LOG_TAG).warning(
    "\(message, privacy: .public) \(String(describing: error))")
}
private func rethrowCancellation(_ error: any Error) throws {
  try Task.checkCancellation()
  if error is CancellationError { throw error }
}
extension ReadableItem {
  fileprivate func seriesContainerIdOrNull() -> String? {
    seriesGroupKey().flatMap { try? seriesContainerId(sourceType: sourceType, seriesKey: $0) }
  }
}
private func replaceSource<T>(
  _ current: [T], _ source: SourceType, _ replacement: [T], _ select: (T) -> SourceType
) -> [T] {
  current.filter { select($0) != source } + replacement
}
private func itemIdChunks(_ ids: [String]) -> [[String]] {
  stride(from: 0, to: ids.count, by: ITEM_ID_LOOKUP_CHUNK_SIZE).map {
    Array(ids[$0..<min($0 + ITEM_ID_LOOKUP_CHUNK_SIZE, ids.count)])
  }
}
private let LOG_TAG = "RemoteCatalogRepo"
private let ITEM_ID_LOOKUP_CHUNK_SIZE = 900
