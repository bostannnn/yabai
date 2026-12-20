import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataLocal
import DataRepository
import FeatureDownloads
import FeatureJournal
import FeatureLibrary
import FeatureLibraryCovers
import FeatureLists
import FeatureReaderComics
import FeatureReaderCore
import Foundation

// The in-process worker, unlike WorkManager, needs progress sync at construction.
// Bind the reader's startup callback after the queue exists. The hydrator and local
// store own the initializer, so the callback cannot retain the reader through it.
private actor ReaderStartup: AppStartupTasks {
  private weak var startup: AppStartupInitializer?
  func bind(_ startup: AppStartupInitializer) { self.startup = startup }
  func initialize() async throws {
    guard let startup else { throw CancellationError() }
    try await startup.initialize()
  }
}

public struct AppStores: Sendable {
  public let preferences: AppPreferences
  public let remoteCatalog: DatabaseRemoteCatalogRepository
  public let catalog: CompositeCatalogRepository
  public let sessions: RoomReaderSessionStore
  public let journal: RoomJournalRepository<JournalDao, RemoteCatalogDao>
  public let downloads: DatabaseDownloadQueueStore
  public let queue: RemoteDownloadQueueController
  public let documents: LocalDocumentRepository
  public let descriptions: BookDescriptionRepository
  public let lists: RoomUserListStore<UserListDao>
  public let listPreferences: RoomListPreferencesStore<ListPreferenceDao>
  public let serverLists: ServerListStores
  public let tagChoices: DatabaseLibraryTagChoiceStore
  public let contributions: RemoteSourceContributions
  public let policy: RemoteSourceConnectivityPolicy
  public let work: ReaderWorkCoordinator
  public let pages: CompositeComicPageSource
  public let comicSession: ComicsReaderSessionAdapter
  public let availability: RemoteItemLocalAvailability
  public let checks: RemoteSourceConnectivityStartupCoordinator
  let coverResolver: RemoteCoverCacheResolver
  let remoteDao: RemoteCatalogDao
  let startup: AppStartupInitializer
  let storage: any SessionSecureStorage
  let http: URLSession
  let deepLHTTP: URLSession
  let downloadSources: [any RemoteItemDownloadDataSource]

  @concurrent static func open(_ config: YabaiAppConfiguration, scope: TaskScope) async throws -> Self {
    try Task.checkCancellation()
    try FileManager.default.createDirectory(at: config.applicationSupport, withIntermediateDirectories: true)
    let database = try UnifiedReaderDatabaseFactory.create(
      at: config.applicationSupport.appendingPathComponent("yabai.sqlite"))
    let now = config.clock
    let preferences = AppPreferences(config, scope: scope)
    let remoteDao = RemoteCatalogDao(database: database)
    let remote = DatabaseRemoteCatalogRepository(remoteCatalogDao: remoteDao)
    let journal = RoomJournalRepository(
      journalDao: JournalDao(database: database), remoteCatalogDao: remoteDao, nowEpochMillis: now)
    let readerStartup = ReaderStartup()
    let sessions = RoomReaderSessionStore(
      readingProgressDao: ReadingProgressDao(database: database),
      readerSessionStateDao: ReaderSessionStateDao(database: database), appStartupTasks: readerStartup,
      writeScope: scope, clock: now)
    let work = ReaderWorkCoordinator(nowEpochMillis: now)
    let policy = RemoteSourceConnectivityPolicy()
    let previews = PersistentComicPagePreviewStore(
      rootDirectory: config.caches.appendingPathComponent("comic-page-previews"))
    let invalidations = DownloadedRemoteComicCacheInvalidationDispatcher()
    let covers = PersistentRemoteCoverStore(filesDirectory: config.applicationSupport, cacheDirectory: config.caches)
    let resolver = RemoteCoverCacheResolver(coverStore: covers, thumbnailGenerator: .init())
    let http = config.client()
    let storage = config.secureStorage ?? KeychainSessionSecureStorage(service: config.keychainService)
    let sources = RemoteSourceContributions(.init(
      config: config, scope: scope, http: http, storage: storage, catalog: remote, sessions: sessions,
      journal: journal, policy: policy, covers: resolver,
      invalidations: invalidations, previews: previews, work: work, serverLists: ServerListDao(database: database)))

    let downloads = DatabaseDownloadQueueStore(downloadQueueDao: DownloadQueueDao(database: database), timeProvider: now)
    let data: [any RemoteItemDownloadDataSource] = sources.downloads.inSourceOrder
    let backfiller = DownloadedRemoteCoverCacheBackfiller(
      cacheDirectory: config.caches, remoteDownloadDataSources: data, coverStore: covers,
      coverAccess: sources.coverAccess, pdfCoverRenderer: CoreGraphicsDownloadedPdfCoverRenderer(),
      readerWorkCoordinator: work, applicationScope: scope)
    let runner = RemoteDownloadWorkerRunner(
      store: downloads, remoteDownloadDataSources: data,
      completionSideEffects: [
        DownloadedRemoteCoverCacheBackfillSideEffect(backfiller: backfiller),
        SourceProgressSyncDownloadCompletionSideEffect(sourceProgressSyncs: sources.progressSyncs.inSourceOrder),
      ], canRunSource: policy.canScheduleDownload, timeProvider: now)
    let worker = TaskDownloadWorkScheduler(scope: scope, runner: runner, monitor: config.network)
    #if DEBUG && targetEnvironment(simulator)
      let scheduler: any DownloadWorkScheduler
      if config.holdLoopbackStop { scheduler = LoopbackStopScheduler(worker: worker) } else { scheduler = worker }
    #else
      let scheduler = worker
    #endif
    let queue = RemoteDownloadQueueController(
      store: downloads, scheduler: scheduler,
      remoteDownloadDataSources: data, timeProvider: now)
    let startup = AppStartupInitializer(remoteDownloadQueueController: queue, remoteSourceConnectivityPolicy: policy)
    await readerStartup.bind(startup)
    let documents = LocalDocumentRepository(
      importsDirectory: config.documents, cacheDirectory: config.caches, filesDirectory: config.applicationSupport,
      importedComicArchiveDao: ImportedComicArchiveDao(database: database), appStartupTasks: startup,
      scope: scope, onItemImported: sessions.restoreItem, previewStore: previews, readerWorkCoordinator: work)
    let downloaded = DownloadedRemoteComicPageSource(
      cacheDirectory: config.caches,
      remoteDownloadDataSources: sources.downloads.inSourceOrder.map(ArchiveDownloadReference.init),
      archiveEntryCache: .init(),
      cacheInvalidationDispatcher: invalidations, previewStore: previews,
      readerWorkCoordinator: work, applicationScope: scope)
    let pages = CompositeComicPageSource(
      localComicPageSource: documents.comicPages, downloadedRemoteComicPageSource: downloaded,
      remotePageSources: sources.comicPages, cacheInvalidationDispatcher: invalidations,
      localDocuments: documents)
    return Self(
      preferences: preferences, remoteCatalog: remote,
      catalog: .init(sampleCatalogRepository: .init(), remoteCatalogRepository: remote),
      sessions: sessions, journal: journal, downloads: downloads, queue: queue, documents: documents,
      descriptions: .init(dao: .init(database: database),
        sourceFor: { [descriptions = sources.descriptions] in descriptions[$0] }, nowEpochMillis: now),
      lists: .init(dao: .init(database: database), now: now),
      listPreferences: .init(dao: .init(database: database), now: now),
      serverLists: provideServerListStores(sources: sources.serverLists),
      tagChoices: .init(dao: .init(database: database), clock: now),
      contributions: sources, policy: policy, work: work, pages: pages,
      comicSession: .init(sessionStore: sessions, directionPreferencesStore: preferences.direction,
        readerModePreferencesStore: preferences.mode, scope: scope),
      availability: .init(remoteDownloadDataSources: data, documentReadCaches: sources.documentReadCaches),
      checks: .init(healthChecks: sources.healthChecks.inSourceOrder, remoteSourceConnectivityPolicy: policy),
      coverResolver: resolver, remoteDao: remoteDao, startup: startup, storage: storage, http: http, deepLHTTP: config.client(deepL: true), downloadSources: data)
  }
}
