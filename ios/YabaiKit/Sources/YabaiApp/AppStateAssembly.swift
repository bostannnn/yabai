import AppCore
import CoreCommon
import CoreModel
import DataLocal
import DataRepository
import FeatureDownloads
import FeatureLibrary
import FeatureLibraryCovers
import FeatureLibraryShelves
import FeatureNavigation
import FeatureReaderCore
import FeatureSettings
import YabaiUI

extension AppStores {
  @MainActor func stateServices(
    config: YabaiAppConfiguration, applicationScope: TaskScope, ownerScope: TaskScope,
    factories: [any ReaderScreenFactory], toasts: AppToastState
  ) -> AppStateServices {
    let assembler = AppLibraryStateAssembler(
      localDocumentRepository: documents, remoteDownloadDataSources: downloadSources,
      remoteItemLocalStateCache: preferences.localState)
    let snapshots = ObserveAppCatalogSnapshotsUseCase(
      settingsPreferencesStore: preferences.settings, libraryRepository: catalog,
      readableItemRepository: catalog, remoteCatalogReadiness: remoteCatalog, localDocumentRepository: documents,
      readerSessionStore: sessions, libraryStateAssembler: assembler)
    let series = LibrarySeriesContinuationResolver()
    let initial = AppInitialUiStateFactory(
      navigationController: .init(sourceNavigationStateCoordinator: .init(preferencesStore: preferences.navigation)),
      activeRouteStore: preferences.route,
      appStateHydrator: .init(
        appStartupTasks: startup, remoteCatalogHydrator: remoteCatalog, localDocumentHydrator: documents,
        readerSessionHydrator: sessions),
      catalogSnapshotsUseCase: snapshots,
      libraryStateRecomputeCoordinator: .init(
        libraryDerivedStateComputer: .init(),
        libraryShelvesStateComputer: .init(seriesContinuationResolver: series),
        shelvesInputResolver: AppLibraryShelvesInputResolver(
          shelvesInputSource: remoteCatalog, libraryStateAssembler: assembler, readerSessionStore: sessions)))
    let covers = RemoteCoverController(
      coverDataSources: contributions.covers, coverAccess: contributions.coverAccess,
      remoteSourceConnectivityPolicy: policy, connectivity: checks, visibleLibraryCoverRegistry: .init(),
      applicationScope: applicationScope, lookup: remoteCatalog.getItemById)
    let library = AppLibraryActionsCoordinator(
      importDocumentUseCase: .init(localDocumentRepository: documents),
      deleteImportedItemUseCase: .init(importedItemDeletionService: DefaultImportedItemDeletionService(
        localDocumentDataSource: documents, readerSessionStore: sessions)),
      deleteRemoteLocalFileUseCase: .init(
        remoteDownloadDataSources: downloadSources, libraryStateAssembler: assembler),
      remoteCoverController: covers)
    let controller = AppRemoteDownloadController(
      libraryActionsCoordinator: library, remoteDownloadQueueController: queue, readableItemLookup: remoteCatalog,
      remoteSourceConnectivityPolicy: policy, remoteSourceConnectivityStartupCoordinator: checks)

    let progress = ReaderSessionProgressStoreAdapter(readerSessionStore: sessions)
    let registry = SourceProgressSyncRegistry(syncs: contributions.progressSyncs.inSourceOrder)
    let pushers = contributions.journalPushers.inSourceOrder
    let flush = FlushPendingRemoteArtifactsUseCase(
      flushPendingSourceProgressUseCase: .init(sourceProgressSyncRegistry: registry),
      remoteJournalPusher: RemoteJournalPusherRegistry(sourcePushers: pushers), sourceJournalPushers: pushers)
    let autoFlush = AppRemoteArtifactAutoFlushPolicy(currentTimeMillis: config.clock)
    let pending = AppPendingProgressFlushCoordinator(
      readerSessionStore: sessions, readableItemRepository: catalog, journalRepository: journal,
      flushPendingRemoteArtifactsUseCase: flush, remoteItemLocalAvailability: availability,
      remoteSourceConnectivityPolicy: policy, remoteCatalogReadiness: remoteCatalog, autoFlushPolicy: autoFlush,
      readerWorkCoordinator: work, currentTimeMillis: config.clock)
    let reader = AppReaderCoordinator(
      libraryProgressRefreshCoordinator: .init(libraryStateAssembler: assembler, readerSessionStore: sessions),
      syncItemProgressUseCase: .init(sourceProgressSyncRegistry: registry),
      pendingProgressFlushCoordinator: pending,
      nextItemResolver: .init(
        libraryStateAssembler: assembler, readerSessionStore: sessions, seriesContinuationResolver: series),
      readableItemLookup: remoteCatalog,
      readableAccessResolver: .init(remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: policy),
      remoteSourceConnectivityPolicy: policy,
      remoteReaderContentPreparer: .init(
        remoteDownloadDataSources: downloadSources, remoteSourceConnectivityPolicy: policy),
      readerWorkCoordinator: work)
    let sources = AppRemoteSourcesCoordinator(
      sources: contributions.orderedSources,
      controllerFactory: .init(
        remoteCoverController: covers, sourceSyncTimes: preferences.syncTimes,
        remoteLibraryCacheStore: remoteCatalog, comicPageSourceCacheController: pages))
    return AppStateServices(
      initial: initial, browse: .init(libraryBrowseStateCoordinator: .init(preferencesStore: preferences.browse)),
      settings: .init(settingsStateCoordinator: .init(preferencesStore: preferences.settings)), downloads: controller,
      catalog: .init(
        libraryRepository: catalog, readableItemRepository: catalog, localDocumentRepository: documents,
        libraryStateAssembler: assembler, observeAppCatalogSnapshotsUseCase: snapshots,
        readerSessionStore: sessions, remoteCoverController: covers),
      library: library,
      readStatus: .init(applyReadStatusChangeUseCase: .init(progressSyncStore: progress, journalRepository: journal)),
      direction: .init(preferencesStore: preferences.direction, readerSessionStore: sessions,
        readableItemRepository: catalog),
      mode: .init(preferencesStore: preferences.mode, readerSessionStore: sessions, readableItemRepository: catalog),
      reader: reader, sources: sources, checks: checks, policy: policy,
      network: .init(networkConnectivityMonitor: config.network,
        serverAddressPreference: StoredSessionServerAddressPreference(preferences: contributions.addressPreferences)),
      notices: .init(), saveEntry: .init(journalRepository: journal),
      keepUploads: .init(progressSyncStore: progress, journalRepository: journal), journal: journal,
      startupRetry: .init(
        readableItemRepository: catalog, readerSessionStore: sessions, journalRepository: journal,
        remoteCatalogReadiness: remoteCatalog, flushPendingRemoteArtifactsUseCase: flush,
        remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: policy, autoFlushPolicy: autoFlush),
      covers: .init(remoteCoverPreloader: .init(
        coverDataSources: contributions.covers, remoteSourceConnectivityPolicy: policy), remoteCoverController: covers),
      pageCache: pages, pages: pages, comicProgress: comicSession, comicPreferences: comicSession,
      sessions: sessions, factories: factories, work: work,
      coldStart: .init(orderStore: preferences.order, coldStartCatalogSeeder: remoteCatalog, libraryGridPager: remoteCatalog),
      pager: remoteCatalog, pagingCache: .init(scope: ownerScope, pager: remoteCatalog),
      badges: .init(readableItemLookup: remoteCatalog, libraryStateAssembler: assembler, readerSessionStore: sessions),
      seriesStacks: .init(readableItemLookup: remoteCatalog, libraryStateAssembler: assembler, readerSessionStore: sessions),
      autoRefresh: .init(lastSyncedAt: preferences.syncTimes.lastSyncedAt, nowEpochMillis: config.clock),
      toasts: toasts)
  }
}
