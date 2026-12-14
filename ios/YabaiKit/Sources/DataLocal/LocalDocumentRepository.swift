import CoreCommon
import CoreDatabase
import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import Foundation

public final class LocalDocumentRepository: LocalDocumentDataSource, LocalDocumentHydrator {
  private let importsDirectory: URL
  private let cacheDirectory: URL
  private let scope: TaskScope
  private let coverSupport: any LocalDocumentCoverSupport
  private let onItemImported: @Sendable (String) -> Void
  private let previewStore: PersistentComicPagePreviewStore?
  private let coverWarmupSemaphore = ComicAsyncSemaphore(permits: 3)
  private let coverMutationMutex = AsyncMutex()
  private let activeCoverWarmups = CurrentValueFlow(0)
  private let importMutex = AsyncMutex()
  private let importProbe: LocalDocumentImportProbe
  private let store: LocalDocumentStore
  public let comicPages: ArchiveComicPageSource<LocalComicPageSource>
  public var isHydratedFlow: CurrentValueFlow<Bool> { store.isHydratedFlow }
  public var importedItemsFlow: CurrentValueFlow<[ReadableItem]> { store.importedItemsFlow }

  public convenience init(importsDirectory: URL, cacheDirectory: URL, filesDirectory: URL,
    importedComicArchiveDao: any LocalDocumentDao, appStartupTasks: (any AppStartupTasks)? = nil,
    scope: TaskScope, onItemImported: @escaping @Sendable (String) -> Void = { _ in },
    previewStore: PersistentComicPagePreviewStore? = nil,
    readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator()) {
    let codecs = defaultComicArchiveCodecs(cacheDirectory: cacheDirectory)
    self.init(importsDirectory: importsDirectory, cacheDirectory: cacheDirectory,
      importedComicArchiveDao: importedComicArchiveDao, appStartupTasks: appStartupTasks ?? NoLocalStartupTasks(),
      scope: scope, comicArchiveCodecs: codecs,
      coverSupport: LocalCoverCache(filesDirectory: filesDirectory, comicArchiveCodecs: codecs),
      onItemImported: onItemImported, previewStore: previewStore, readerWorkCoordinator: readerWorkCoordinator)
  }
  private init(importsDirectory: URL, cacheDirectory: URL,
    importedComicArchiveDao: any LocalDocumentDao, appStartupTasks: any AppStartupTasks,
    scope: TaskScope, comicArchiveCodecs: [any ComicArchiveCodec], coverSupport: any LocalDocumentCoverSupport,
    onItemImported: @escaping @Sendable (String) -> Void, previewStore: PersistentComicPagePreviewStore?,
    readerWorkCoordinator: ReaderWorkCoordinator) {
    self.importsDirectory = importsDirectory; self.cacheDirectory = cacheDirectory; self.scope = scope
    self.coverSupport = coverSupport; self.onItemImported = onItemImported; self.previewStore = previewStore
    importProbe = LocalDocumentImportProbe(comicArchiveCodecs: comicArchiveCodecs)
    let store = LocalDocumentStore(appStartupTasks: appStartupTasks, importedComicArchiveDao: importedComicArchiveDao,
      persistedCoverUriResolver: { coverSupport.resolvePersistedCoverUri(itemId: $0, coverFileName: $1) },
      documentUriResolver: { resolvedLocalDocumentUri($0, importsDirectory: importsDirectory) },
      documentUriStorageResolver: { uri in
        guard let url = URL(string: uri), url.isFileURL,
          url.standardizedFileURL.deletingLastPathComponent() == importsDirectory.standardizedFileURL else { return uri }
        return url.lastPathComponent
      })
    self.store = store
    comicPages = LocalComicPageSource(findRecord: { store.findRecord(itemId: $0) }).makePageSource(
      cacheDirectory: cacheDirectory, comicArchiveCodecs: comicArchiveCodecs, scope: scope,
      previewStore: previewStore, readerWorkCoordinator: readerWorkCoordinator)
  }
  public func getImportedItems() -> [ReadableItem] { store.getImportedItems() }
  public func hydrate() async throws {
    if isHydratedFlow.value { return }
    // A snapshot read before deletion must never resurrect the row after deletion.
    try await coverMutationMutex.withLock { [self] in
      if isHydratedFlow.value { return }
      let persisted = try await store.hydrate()
      warmImportedCovers(persisted.map(\.id))
    }
  }
  public func `import`(url: URL) async throws -> ReadableItem? {
    // Serialize filename selection/copy through persistence with removal. Both paths take
    // the import lock before the cover lock; warm-up takes only its semaphore and cover lock.
    try await importMutex.withLock { [self] in
      guard let copy = try await probeLocalDocumentCopy(url: url, importsDirectory: importsDirectory,
        cacheDirectory: cacheDirectory, probe: importProbe) else { return nil }
      defer { copy.discardStaging() }
      let (input, replacing) = try await store.resolveImport(copy.record)
      let recordWithCover = try await coverMutationMutex.withLock { [self] in
        if replacing {
          comicPages.clearItem(itemId: input.id)
          try await previewStore?.clear()
        }
        try Task.checkCancellation()
        let rollback = try copy.install()
        var committed = false
        defer { if !committed { rollback() } }
        let cover = try await coverSupport.prepare(record: input, forceRefresh: true)
        defer { cover.finish(committed) }
        try await store.upsert(record: cover.record) {
          committed = true
          onItemImported(input.id)
        }
        return cover.record
      }
      if recordWithCover.coverUri == nil { warmImportedCovers([recordWithCover.id]) }
      return recordToReadableItem(recordWithCover)
    }
  }
  public func removeById(itemId: String) async throws -> Bool {
    try await removeById(itemId: itemId, onCommitted: {})
  }
  @concurrent public func removeById(itemId: String, onCommitted: @Sendable () -> Void) async throws -> Bool {
    try await importMutex.withLock { [self] in
      try await coverMutationMutex.withLock { [self] in
        let removed = try await store.remove(itemId: itemId) { record in
          removeLocalDocumentCopy(uri: record.uri, importsDirectory: importsDirectory)
          comicPages.clearItem(itemId: itemId)
          coverSupport.clear(itemId: itemId)
          onCommitted()
        }
        return removed != nil
      }
    }
  }
  public func getPageCount(item: ReadableItem) -> Int { store.findRecord(itemId: item.id)?.pageCount ?? 0 }
  public func getDocumentUri(item: ReadableItem) -> URL? { store.findRecord(itemId: item.id).flatMap { URL(string: $0.uri) } }
  private func warmImportedCovers(_ itemIds: [String]) {
    for id in distinctText(itemIds) {
      activeCoverWarmups.update { $0 += 1 }
      scope.launch { [self] in
        defer { activeCoverWarmups.update { $0 -= 1 } }
        try await coverWarmupSemaphore.withPermit { [self] in
          try await coverMutationMutex.withLock { [self] in
            guard let current = store.findRecord(itemId: id), current.coverUri == nil else { return }
            let cover = try await coverSupport.prepare(record: current, forceRefresh: false)
            var committed = false
            defer { cover.finish(committed) }
            if cover.record.coverUri.map(textKey) == current.coverUri.map(textKey) { return }
            if store.findRecord(itemId: id) != current { return }
            try await store.upsert(record: cover.record) { committed = true }
          }
        }
      }
    }
  }
  // Internal deterministic test barrier, also drains tasks whose cover URI does not change.
  func awaitCoverWarmups() async throws {
    for try await active in activeCoverWarmups { if active == 0 { return } }
  }
  static func createForTesting(importsDirectory: URL, cacheDirectory: URL, filesDirectory: URL,
    importedComicArchiveDao: any LocalDocumentDao, appStartupTasks: any AppStartupTasks,
    scope: TaskScope, comicArchiveCodecs: [any ComicArchiveCodec], coverSupport: any LocalDocumentCoverSupport,
    onItemImported: @escaping @Sendable (String) -> Void = { _ in }, previewStore: PersistentComicPagePreviewStore? = nil,
    readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator()) -> LocalDocumentRepository {
    LocalDocumentRepository(importsDirectory: importsDirectory, cacheDirectory: cacheDirectory,
      importedComicArchiveDao: importedComicArchiveDao, appStartupTasks: appStartupTasks, scope: scope,
      comicArchiveCodecs: comicArchiveCodecs, coverSupport: coverSupport, onItemImported: onItemImported,
      previewStore: previewStore, readerWorkCoordinator: readerWorkCoordinator)
  }
}
