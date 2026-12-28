import AppCore
import CoreCommon
import CoreDatabase
import CoreModel
import DataLocal
import FeatureDownloads
import FeatureLibrary
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureSettings
import YabaiUI
@testable import DataRepository

@MainActor final class AppOwnerHarness {
  let scope = TaskScope()
  let application = TaskScope()
  let events = CurrentValueFlow<[String]>([])
  let probe: OwnerProbe
  let grid: OwnerGrid
  let theme: OwnerTheme
  let browse: OwnerBrowse
  let route: OwnerRouteStore
  let catalog = LibraryTestCatalog([akiraIssue(1), akiraIssue(2), grimmoryBook], [comicsLibrary, booksLibrary])
  let sessions: any ReaderSessionStore
  let documents = OwnerDocuments()
  let kavitaDownloads = LibraryTestDownloads()
  let policy = RemoteSourceConnectivityPolicy()
  let journal = OwnerJournal()
  let pages = OwnerPages()
  let direction = TestDirectionPreferences()
  let mode = TestModePreferences()
  let scheduler = OwnerScheduler()
  let queueDao: DownloadQueueDao
  let network = OwnerNetwork()
  let shelves: OwnerShelves
  let lists: ListsHarness
  let remoteGate = ReaderTestGate()
  let initial: AppInitialUiStateFactory
  let owner: AppViewModel

  init(hydrated: Bool = true, composite: DatabaseRemoteCatalogRepository? = nil,
       saved: AppActiveRouteSnapshot? = nil, restores: [String] = [],
       sessions: any ReaderSessionStore = PendingStore(), initialCatalog: LaunchCatalog? = nil,
       sampleItems: [ReadableItem]? = nil, readerSyncs: [any SourceProgressSync] = []) throws {
    if let sampleItems { catalog.items.set(sampleItems) }
    if let initialCatalog {
      catalog.libraries.set(initialCatalog.libraries)
      catalog.items.set(initialCatalog.items)
    }
    self.sessions = sessions
    let events = self.events
    let source = FixtureRemoteSource(.KAVITA, backup: false)
    probe = OwnerProbe(events, session: source.typedSessionFlow)
    theme = OwnerTheme(events: events)
    browse = OwnerBrowse(events: events)
    grid = try OwnerGrid(events, restores: restores)
    route = OwnerRouteStore(events)
    route.saved.set(saved)
    lists = try ListsHarness()
    shelves = OwnerShelves(sessions: sessions)
    catalog.isHydratedFlow.set(hydrated)
    let repository: any LibraryRepository & ReadableItemRepository
    if let composite {
      repository = CompositeCatalogRepository(
        sampleCatalogRepository: SampleCatalogRepository(), remoteCatalogRepository: composite)
      documents.importedItemsFlow.set([ownerCBZ])
    } else {
      repository = catalog
    }
    let downloads = [kavitaDownloads, LibraryTestDownloads([grimmoryBook.id], source: .GRIMMORY)]
    let assembler = AppLibraryStateAssembler(localDocumentRepository: documents, remoteDownloadDataSources: downloads)
    let snapshots = ObserveAppCatalogSnapshotsUseCase(
      settingsPreferencesStore: theme, libraryRepository: repository, readableItemRepository: repository,
      remoteCatalogReadiness: catalog, localDocumentRepository: documents, readerSessionStore: sessions,
      libraryStateAssembler: assembler)
    let noop = OwnerHydration {}
    let hydrate = OwnerHydration { [remoteGate] in
      if let composite {
        try await remoteGate.wait()
        try await composite.hydrate()
      }
    }
    initial = .init(
      navigationController: .init(sourceNavigationStateCoordinator: .init(preferencesStore: OwnerNavigationStore())),
      activeRouteStore: route,
      appStateHydrator: .init(
        appStartupTasks: OwnerHydration { events.update { $0.append("startup") } },
        remoteCatalogHydrator: hydrate, localDocumentHydrator: noop, readerSessionHydrator: noop),
      catalogSnapshotsUseCase: snapshots,
      libraryStateRecomputeCoordinator: .init(
        libraryDerivedStateComputer: .init(),
        libraryShelvesStateComputer: .init(seriesContinuationResolver: .init()), shelvesInputResolver: shelves))

    let covers = coverController(TestCoverSource(), application)
    let library = AppLibraryActionsCoordinator(
      importDocumentUseCase: .init(localDocumentRepository: documents),
      deleteImportedItemUseCase: .init(importedItemDeletionService: DefaultImportedItemDeletionService(
        localDocumentDataSource: documents, readerSessionStore: sessions)),
      deleteRemoteLocalFileUseCase: .init(remoteDownloadDataSources: downloads, libraryStateAssembler: assembler),
      remoteCoverController: covers)
    let checks = RemoteSourceConnectivityStartupCoordinator(healthChecks: [probe], remoteSourceConnectivityPolicy: policy)
    let lookup = LibraryMemberLookup(members: [akiraIssue(1), akiraIssue(2)])
    queueDao = DownloadQueueDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let queue = DatabaseDownloadQueueStore(downloadQueueDao: queueDao)
    let controller = AppRemoteDownloadController(
      libraryActionsCoordinator: library, remoteDownloadQueueController: .init(
        store: queue, scheduler: scheduler, remoteDownloadDataSources: downloads),
      readableItemLookup: lookup, remoteSourceConnectivityPolicy: policy,
      remoteSourceConnectivityStartupCoordinator: checks)
    let comic = ComicsReaderSessionAdapter(
      sessionStore: sessions, directionPreferencesStore: direction, readerModePreferencesStore: mode, scope: application)
    let progress = ReaderSessionProgressStoreAdapter(readerSessionStore: sessions)
    let work = ReaderWorkCoordinator()
    let autoFlush = AppRemoteArtifactAutoFlushPolicy()
    let availability = RemoteItemLocalAvailability(remoteDownloadDataSources: downloads)
    let flush = FlushPendingRemoteArtifactsUseCase(
      flushPendingSourceProgressUseCase: .init(sourceProgressSyncRegistry: .init(syncs: [])),
      remoteJournalPusher: RemoteJournalPusherRegistry(sourcePushers: []), sourceJournalPushers: [])
    let pending = AppPendingProgressFlushCoordinator(
      readerSessionStore: sessions, readableItemRepository: repository, journalRepository: journal,
      flushPendingRemoteArtifactsUseCase: flush, remoteItemLocalAvailability: availability,
      remoteSourceConnectivityPolicy: policy, remoteCatalogReadiness: catalog,
      autoFlushPolicy: autoFlush, readerWorkCoordinator: work)
    let reader = AppReaderCoordinator(
      libraryProgressRefreshCoordinator: .init(libraryStateAssembler: assembler, readerSessionStore: sessions),
      syncItemProgressUseCase: .init(sourceProgressSyncRegistry: .init(syncs: readerSyncs)),
      pendingProgressFlushCoordinator: pending,
      nextItemResolver: .init(libraryStateAssembler: assembler, readerSessionStore: sessions),
      readableItemLookup: lookup,
      readableAccessResolver: .init(remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: policy),
      remoteSourceConnectivityPolicy: policy,
      remoteReaderContentPreparer: .init(remoteDownloadDataSources: downloads, remoteSourceConnectivityPolicy: policy),
      readerWorkCoordinator: work)
    let times = SourceSyncTimeStore(suiteName: nil)
    let sources = AppRemoteSourcesCoordinator(
      sources: [.KAVITA: source,
                .GRIMMORY: FixtureRemoteSource(.GRIMMORY, backup: false)],
      controllerFactory: .init(
        remoteCoverController: covers, sourceSyncTimes: times,
        remoteLibraryCacheStore: FixtureLibraryCache(), comicPageSourceCacheController: pages))
    let services = AppStateServices(
      initial: initial, browse: .init(libraryBrowseStateCoordinator: .init(preferencesStore: browse)),
      settings: .init(settingsStateCoordinator: .init(preferencesStore: theme)), downloads: controller,
      catalog: .init(
        libraryRepository: repository, readableItemRepository: repository, localDocumentRepository: documents,
        libraryStateAssembler: assembler, observeAppCatalogSnapshotsUseCase: snapshots,
        readerSessionStore: sessions, remoteCoverController: covers),
      library: library,
      readStatus: .init(applyReadStatusChangeUseCase: .init(progressSyncStore: progress, journalRepository: journal)),
      direction: .init(preferencesStore: direction, readerSessionStore: sessions, readableItemRepository: repository),
      mode: .init(preferencesStore: mode, readerSessionStore: sessions, readableItemRepository: repository),
      reader: reader, sources: sources, checks: checks, policy: policy,
      network: .init(networkConnectivityMonitor: network, serverAddressPreference: network),
      notices: .init(), saveEntry: .init(journalRepository: journal),
      keepUploads: .init(progressSyncStore: progress, journalRepository: journal), journal: journal,
      startupRetry: .init(
        readableItemRepository: repository, readerSessionStore: sessions, journalRepository: journal,
        remoteCatalogReadiness: catalog, flushPendingRemoteArtifactsUseCase: flush,
        remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: policy, autoFlushPolicy: autoFlush),
      covers: .init(remoteCoverPreloader: .init(coverDataSources: [:], remoteSourceConnectivityPolicy: policy),
                    remoteCoverController: covers),
      pageCache: pages, pages: pages, comicProgress: comic, comicPreferences: comic,
      sessions: sessions, factories: [], work: work,
      coldStart: .init(orderStore: grid, coldStartCatalogSeeder: grid, libraryGridPager: grid),
      pager: grid, pagingCache: .init(scope: scope, pager: grid),
      badges: .init(readableItemLookup: lookup, libraryStateAssembler: assembler, readerSessionStore: sessions),
      seriesStacks: .init(readableItemLookup: lookup, libraryStateAssembler: assembler, readerSessionStore: sessions),
      autoRefresh: .init(sourceSyncTimes: times), toasts: AppToastState())
    owner = try AppViewModel(services: services, scope: scope)
    events.set([])
  }

  func stop() {
    owner.onCleared()
    application.cancel()
    lists.stop()
  }
}
