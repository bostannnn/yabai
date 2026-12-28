import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import YabaiUI

/// The app supplies one graph. The route, navigation and recompute instances come from
/// the factory that initialized them. The paging cache uses the owner's scope.
@MainActor public final class AppStateServices {
  let initial: AppInitialUiStateFactory
  let browse: AppLibraryBrowseController
  let settings: AppSettingsController
  let downloads: AppRemoteDownloadController
  let catalog: AppCatalogStateCoordinator
  let library: AppLibraryActionsCoordinator
  let readStatus: AppLibraryReadStatusController
  package let direction: AppComicReadingDirectionController
  package let mode: AppComicReaderModeController
  let reader: AppReaderCoordinator
  let sources: AppRemoteSourcesCoordinator
  let checks: RemoteSourceConnectivityStartupCoordinator
  let policy: RemoteSourceConnectivityPolicy
  let network: AppNetworkChangeCoordinator
  let notices: AppProgressSyncNoticeController
  let saveEntry: JournalEntrySaveUseCase
  let keepUploads: KeepUploadsOnDeviceUseCase
  let journal: any JournalRepository
  let startupRetry: AppProgressSyncStartupRetryCoordinator
  let covers: AppCoverPreloadController
  let pageCache: any ComicPageSourceCacheController
  let pages: any ComicPageSource
  let comicProgress: any ComicReaderProgressStore
  let comicPreferences: any ComicReaderPreferencesStore
  let sessions: any ReaderSessionStore
  let factories: [any ReaderScreenFactory]
  let work: ReaderWorkCoordinator
  let coldStart: AppColdStartLibraryViewCoordinator
  let pager: any LibraryGridPager
  let pagingCache: LibraryGridPagingCache
  package let seriesStacks: AppSeriesStackResolver
  let badges: AppPagedWindowBadgeResolver
  let autoRefresh: AppLibraryAutoRefreshCoordinator
  let toasts: AppToastState

  public init(
    initial: AppInitialUiStateFactory,
    browse: AppLibraryBrowseController,
    settings: AppSettingsController,
    downloads: AppRemoteDownloadController,
    catalog: AppCatalogStateCoordinator,
    library: AppLibraryActionsCoordinator,
    readStatus: AppLibraryReadStatusController,
    direction: AppComicReadingDirectionController,
    mode: AppComicReaderModeController,
    reader: AppReaderCoordinator,
    sources: AppRemoteSourcesCoordinator,
    checks: RemoteSourceConnectivityStartupCoordinator,
    policy: RemoteSourceConnectivityPolicy,
    network: AppNetworkChangeCoordinator,
    notices: AppProgressSyncNoticeController,
    saveEntry: JournalEntrySaveUseCase,
    keepUploads: KeepUploadsOnDeviceUseCase,
    journal: any JournalRepository,
    startupRetry: AppProgressSyncStartupRetryCoordinator,
    covers: AppCoverPreloadController,
    pageCache: any ComicPageSourceCacheController,
    pages: any ComicPageSource,
    comicProgress: any ComicReaderProgressStore,
    comicPreferences: any ComicReaderPreferencesStore,
    sessions: any ReaderSessionStore,
    factories: [any ReaderScreenFactory],
    work: ReaderWorkCoordinator,
    coldStart: AppColdStartLibraryViewCoordinator,
    pager: any LibraryGridPager,
    pagingCache: LibraryGridPagingCache,
    badges: AppPagedWindowBadgeResolver,
    seriesStacks: AppSeriesStackResolver,
    autoRefresh: AppLibraryAutoRefreshCoordinator,
    toasts: AppToastState
  ) {
    self.initial = initial
    self.browse = browse
    self.settings = settings
    self.downloads = downloads
    self.catalog = catalog
    self.library = library
    self.readStatus = readStatus
    self.direction = direction
    self.mode = mode
    self.reader = reader
    reader.opening.downloads = downloads
    self.sources = sources
    self.checks = checks
    self.policy = policy
    self.network = network
    self.notices = notices
    self.saveEntry = saveEntry
    self.keepUploads = keepUploads
    self.journal = journal
    self.startupRetry = startupRetry
    self.covers = covers
    self.pageCache = pageCache
    self.pages = pages
    self.comicProgress = comicProgress
    self.comicPreferences = comicPreferences
    self.sessions = sessions
    self.factories = factories
    self.work = work
    self.coldStart = coldStart
    self.pager = pager
    self.pagingCache = pagingCache
    self.badges = badges
    self.seriesStacks = seriesStacks
    self.autoRefresh = autoRefresh
    self.toasts = toasts
  }
}
