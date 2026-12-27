import AppCore
import AppGrimmory
import AppKavita
import CoreCommon
import CoreModel
import DataLocal
import DataRepository
import FeatureDownloads
import FeatureLibrary
import FeatureLibraryCovers
import FeatureLibraryShelves
import FeatureNavigation
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences
import FeatureSettings
import Foundation
import YabaiUI

func onlineRemoteSourceConnectivityPolicy() -> RemoteSourceConnectivityPolicy {
  let policy = RemoteSourceConnectivityPolicy()
  policy.markReachable(.KAVITA)
  policy.markReachable(.GRIMMORY)
  return policy
}

// Swift Testing creates one suite instance per case. Keep all owners created by a
// recreation test together so its defer also covers a throwing second construction.
@MainActor final class AppViewModelTestSupport {
  private var owners: [AppViewModel] = []
  private let application = TaskScope()
  let clock = TestClock()
  private(set) var queue = TestDownloadQueueStore()

  func clearViewModel() {
    for owner in owners { owner.onCleared() }
    owners.removeAll()
    application.cancel()
  }

  func createViewModel(
    sampleItems: [ReadableItem] = [],
    importedRepository documents: FakeLocalDocumentRepository = .init(),
    pageSource: any ComicPageSource = FakeComicPageSource(),
    progressStore: any ComicReaderProgressStore = FakeComicReaderProgressStore(),
    preferencesStore: any ComicReaderPreferencesStore = FakeComicReaderPreferencesStore(),
    comicReadingDirectionPreferencesStore direction: any ComicReadingDirectionPreferencesStore = FakeComicReadingDirectionPreferencesStore(),
    comicReaderModePreferencesStore mode: any ComicReaderModePreferencesStore = FakeComicReaderModePreferencesStore(),
    settingsPreferencesStore settings: any SettingsPreferencesStore = FakeSettingsPreferencesStore(),
    settingsStateCoordinator: SettingsStateCoordinator? = nil,
    settingsController: AppSettingsController? = nil,
    sourceNavigationPreferencesStore navigation: any SourceNavigationPreferencesStore = FakeSourceNavigationPreferencesStore(),
    activeRouteStore: any AppActiveRouteStore = FakeAppActiveRouteStore(),
    sourceSyncTimes times: SourceSyncTimeStore = .init(suiteName: nil),
    libraryBrowsePreferencesStore browse: any LibraryBrowsePreferencesStore = FakeLibraryBrowsePreferencesStore(),
    libraryBrowseStateCoordinator: LibraryBrowseStateCoordinator? = nil,
    libraryBrowseController: AppLibraryBrowseController? = nil,
    readerSessionStore sessions: FakeReaderSessionStore = .init(),
    kavitaCatalogSyncer: any KavitaCatalogSyncer = FakeKavitaCatalogSyncer(),
    kavitaCredentialStore: any KavitaCredentialStore = FakeKavitaCredentialStore(),
    kavitaCoverRepository: any KavitaCoverDataSource = FakeKavitaCoverRepository(),
    remoteLibraryCacheStore: any RemoteLibraryCacheStore = FakeRemoteLibraryCacheStore(),
    grimmoryCatalogSyncer: any GrimmoryCatalogSyncer = FakeGrimmoryCatalogSyncer(),
    grimmoryCredentialStore: any GrimmoryCredentialStore = FakeGrimmoryCredentialStore(),
    grimmoryCoverRepository: any GrimmoryCoverDataSource = FakeGrimmoryCoverRepository(),
    grimmoryContentRepository: any GrimmoryContentDataSource = FakeGrimmoryContentRepository(),
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource]? = nil,
    comicPageSourceCacheController pages: any ComicPageSourceCacheController = FakeComicPageSourceCacheController(),
    remoteCatalogReadiness readiness: FakeRemoteCatalogReadiness = .init(),
    sourceProgressSyncs: [any SourceProgressSync] = [],
    remoteSourceConnectivityPolicy policy: RemoteSourceConnectivityPolicy = onlineRemoteSourceConnectivityPolicy(),
    remoteSourceHealthChecks: [any RemoteSourceHealthCheck] = [],
    appNetworkConnectivityMonitor: any AppNetworkConnectivityMonitor = FakeAppNetworkConnectivityMonitor(),
    appStartupTasks: any AppStartupTasks = NoStartupTasks(),
    remoteItemLocalStateCache: any RemoteItemLocalStateCache = EmptyRemoteItemLocalStateCache(),
    coverPreloadController: AppCoverPreloadController? = nil,
    readerFactories: [any ReaderScreenFactory] = [],
    progressSyncNoticeController: AppProgressSyncNoticeController = .init(),
    progressSyncStartupRetryCoordinator: AppProgressSyncStartupRetryCoordinator? = nil,
    journalRepository journal: any JournalRepository = FakeJournalRepository(),
    libraryRepository: FakeLibraryRepository = .init(libraries: [
      .init(id: SourceType.KAVITA.remoteLibraryId("k-comics"), sourceType: .KAVITA, title: "Comics",
            remoteId: "k-comics", contentType: .COMICS)
    ]),
    readableItemRepository: FakeReadableItemRepository? = nil,
    scope: TaskScope = TaskScope()
  ) throws -> AppViewModel {
    let grid = try EmptyGrid()
    let catalog = readableItemRepository ?? FakeReadableItemRepository(items: sampleItems)
    let downloads = remoteDownloadDataSources ?? [grimmoryContentRepository]
    let work = ReaderWorkCoordinator()
    let assembler = AppLibraryStateAssembler(
      localDocumentRepository: documents, remoteDownloadDataSources: downloads,
      remoteItemLocalStateCache: remoteItemLocalStateCache)
    let snapshots = ObserveAppCatalogSnapshotsUseCase(
      settingsPreferencesStore: settings, libraryRepository: libraryRepository,
      readableItemRepository: catalog, remoteCatalogReadiness: readiness,
      localDocumentRepository: documents, readerSessionStore: sessions, libraryStateAssembler: assembler)
    let initial = AppInitialUiStateFactory(
      navigationController: .init(sourceNavigationStateCoordinator: .init(preferencesStore: navigation)),
      activeRouteStore: activeRouteStore,
      appStateHydrator: .init(
        appStartupTasks: appStartupTasks, remoteCatalogHydrator: readiness, localDocumentHydrator: documents,
        readerSessionHydrator: sessions),
      catalogSnapshotsUseCase: snapshots,
      libraryStateRecomputeCoordinator: .init(
        libraryDerivedStateComputer: .init(), libraryShelvesStateComputer: .init(seriesContinuationResolver: .init())))

    let coverSources: [SourceType: any RemoteCoverDataSource] = [
      .KAVITA: kavitaCoverRepository, .GRIMMORY: grimmoryCoverRepository
    ]
    let covers = RemoteCoverController(
      coverDataSources: coverSources, coverAccess: [
        .KAVITA: KavitaCoverAccess(credentialStore: kavitaCredentialStore),
        .GRIMMORY: GrimmoryCoverAccess(credentialStore: grimmoryCredentialStore)
      ], remoteSourceConnectivityPolicy: policy, visibleLibraryCoverRegistry: .init(), applicationScope: application)
    let library = AppLibraryActionsCoordinator(
      importDocumentUseCase: .init(localDocumentRepository: documents),
      deleteImportedItemUseCase: .init(importedItemDeletionService: DefaultImportedItemDeletionService(
        localDocumentDataSource: documents, readerSessionStore: sessions)),
      deleteRemoteLocalFileUseCase: .init(remoteDownloadDataSources: downloads, libraryStateAssembler: assembler),
      remoteCoverController: covers)

    let checks = RemoteSourceConnectivityStartupCoordinator(
      healthChecks: remoteSourceHealthChecks, remoteSourceConnectivityPolicy: policy)
    let store = TestDownloadQueueStore()
    queue = store
    let runner = RemoteDownloadWorkerRunner(
      store: store, remoteDownloadDataSources: downloads,
      completionSideEffects: [SourceProgressSyncDownloadCompletionSideEffect(sourceProgressSyncs: sourceProgressSyncs)],
      canRunSource: policy.canScheduleDownload)
    // Keep the worker online independently of simulated app connectivity changes.
    // The production scheduler coalesces overlapping checks for the same queue row.
    let scheduler = TaskDownloadWorkScheduler(
      scope: application, runner: runner, monitor: FakeAppNetworkConnectivityMonitor(initialAvailable: true))
    let controller = AppRemoteDownloadController(
      libraryActionsCoordinator: library, remoteDownloadQueueController: .init(
        store: store, scheduler: scheduler, remoteDownloadDataSources: downloads),
      readableItemLookup: catalog, remoteSourceConnectivityPolicy: policy,
      remoteSourceConnectivityStartupCoordinator: checks)
    let progress = ReaderSessionProgressStoreAdapter(readerSessionStore: sessions)
    let registry = SourceProgressSyncRegistry(syncs: sourceProgressSyncs)
    let availability = RemoteItemLocalAvailability(remoteDownloadDataSources: downloads)
    let flush = FlushPendingRemoteArtifactsUseCase(
      flushPendingSourceProgressUseCase: .init(sourceProgressSyncRegistry: registry),
      remoteJournalPusher: RemoteJournalPusherRegistry(sourcePushers: []), sourceJournalPushers: [])
    let autoFlush = AppRemoteArtifactAutoFlushPolicy(currentTimeMillis: clock.now)
    let pending = AppPendingProgressFlushCoordinator(
      readerSessionStore: sessions, readableItemRepository: catalog, journalRepository: journal,
      flushPendingRemoteArtifactsUseCase: flush, remoteItemLocalAvailability: availability,
      remoteSourceConnectivityPolicy: policy, remoteCatalogReadiness: readiness,
      autoFlushPolicy: autoFlush, currentTimeMillis: clock.now, sleep: clock.sleep)
    let reader = AppReaderCoordinator(
      libraryProgressRefreshCoordinator: .init(libraryStateAssembler: assembler, readerSessionStore: sessions),
      syncItemProgressUseCase: .init(sourceProgressSyncRegistry: registry),
      pendingProgressFlushCoordinator: pending,
      nextItemResolver: .init(libraryStateAssembler: assembler, readerSessionStore: sessions),
      readableItemLookup: catalog,
      readableAccessResolver: .init(remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: policy),
      remoteSourceConnectivityPolicy: policy,
      remoteReaderContentPreparer: .init(remoteDownloadDataSources: downloads, remoteSourceConnectivityPolicy: policy),
      readerWorkCoordinator: work, sleep: clock.sleep)
    let sources = AppRemoteSourcesCoordinator(
      sources: [
        .KAVITA: AppKavitaRemoteSource(
          kavitaCoordinator: .init(kavitaCatalogSyncer: kavitaCatalogSyncer,
            kavitaCredentialStore: kavitaCredentialStore, remoteSourceConnectivityPolicy: policy),
          kavitaCredentialStore: kavitaCredentialStore),
        .GRIMMORY: AppGrimmoryRemoteSource(
          grimmoryCoordinator: .init(grimmoryCatalogSyncer: grimmoryCatalogSyncer,
            grimmoryCredentialStore: grimmoryCredentialStore, remoteSourceConnectivityPolicy: policy),
          grimmoryCredentialStore: grimmoryCredentialStore)
      ],
      controllerFactory: .init(remoteCoverController: covers, sourceSyncTimes: times,
        remoteLibraryCacheStore: remoteLibraryCacheStore, comicPageSourceCacheController: pages))
    let services = AppStateServices(
      initial: initial,
      browse: libraryBrowseController ?? .init(
        libraryBrowseStateCoordinator: libraryBrowseStateCoordinator ?? .init(preferencesStore: browse)),
      settings: settingsController ?? .init(
        settingsStateCoordinator: settingsStateCoordinator ?? .init(preferencesStore: settings)),
      downloads: controller,
      catalog: .init(
        libraryRepository: libraryRepository, readableItemRepository: catalog, localDocumentRepository: documents,
        libraryStateAssembler: assembler, observeAppCatalogSnapshotsUseCase: snapshots,
        readerSessionStore: sessions, remoteCoverController: covers),
      library: library,
      readStatus: .init(applyReadStatusChangeUseCase: .init(progressSyncStore: progress)),
      direction: .init(preferencesStore: direction, readerSessionStore: sessions, readableItemRepository: catalog),
      mode: .init(preferencesStore: mode, readerSessionStore: sessions, readableItemRepository: catalog),
      reader: reader, sources: sources, checks: checks, policy: policy,
      network: .init(networkConnectivityMonitor: appNetworkConnectivityMonitor, serverAddressPreference: NoAddressPreference()),
      notices: progressSyncNoticeController, saveEntry: .init(journalRepository: journal),
      keepUploads: .init(progressSyncStore: progress, journalRepository: journal), journal: journal,
      startupRetry: progressSyncStartupRetryCoordinator ?? .init(
        readableItemRepository: catalog, readerSessionStore: sessions, journalRepository: journal,
        remoteCatalogReadiness: readiness, flushPendingRemoteArtifactsUseCase: flush,
        remoteItemLocalAvailability: availability, remoteSourceConnectivityPolicy: policy, autoFlushPolicy: autoFlush),
      covers: coverPreloadController ?? .init(remoteCoverPreloader: .init(
        coverDataSources: coverSources, remoteSourceConnectivityPolicy: policy), remoteCoverController: covers),
      pageCache: pages, pages: pageSource, comicProgress: progressStore, comicPreferences: preferencesStore,
      sessions: sessions, factories: readerFactories, work: work,
      coldStart: .init(orderStore: grid, coldStartCatalogSeeder: grid, libraryGridPager: grid),
      pager: grid, pagingCache: .init(scope: scope, pager: grid),
      badges: .init(readableItemLookup: catalog, libraryStateAssembler: assembler, readerSessionStore: sessions),
      seriesStacks: .init(readableItemLookup: catalog, libraryStateAssembler: assembler, readerSessionStore: sessions),
      autoRefresh: .init(sourceSyncTimes: times), toasts: AppToastState())
    let owner = try AppViewModel(services: services, scope: scope)
    owners.append(owner)
    try owner.start()
    return owner
  }
}

extension Array {
  var only: Element? { count == 1 ? first : nil }
}

let remoteBook = sampleItem(id: "grimmory-epub", title: "Remote Book", format: .EPUB).copy {
  $0.sourceType = .GRIMMORY
  $0.libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books")
}

func kavitaComic(_ title: String = "Downloaded Comic") -> ReadableItem {
  sampleItem(id: "kavita-cbz", title: title, format: .CBZ).copy {
    $0.libraryId = SourceType.KAVITA.remoteLibraryId("kavita-comics")
    $0.remoteId = "chapter-1"
  }
}

func akiraIssue(_ number: Int) -> ReadableItem {
  sampleItem(id: "chapter-\(number)", title: "Akira 00\(number)", format: .CBZ).copy {
    $0.remoteFileType = "series-7"
    $0.comicMetadata = .init(series: "Akira", issueTitle: "Issue \(number)")
  }
}
