import AppCore
import AppKavita
import CoreModel
import DataKavita
import FeatureReaderComics

extension KavitaPageSource: SourceComicPages {}

extension RemoteSourceContributions {
  mutating func addKavita(_ input: SourceInputs) {
    let store = KeychainKavitaCredentialStore(storage: input.storage)
    let factory = ClosureKavitaApiFactory { [http = input.http] in
      KtorKavitaApi(httpClient: http, baseUrl: $0)
    }
    let syncer = KavitaCatalogSyncService(
      kavitaApiFactory: factory, remoteCatalogWriter: input.catalog, readerSessionStore: input.sessions,
      journalRepository: input.journal, nowEpochMillis: input.config.clock)
    let coordinator = AppKavitaCoordinator(
      kavitaCatalogSyncer: syncer, kavitaCredentialStore: store, remoteSourceConnectivityPolicy: input.policy)
    remoteSources[.KAVITA] = AppKavitaRemoteSource(kavitaCoordinator: coordinator, kavitaCredentialStore: store)
    healthChecks[.KAVITA] = KavitaRemoteSourceHealthCheck(kavitaApiFactory: factory, kavitaCredentialStore: store)
    addressPreferences[.KAVITA] = SourceSessionServerAddressPreference<KavitaStoredSession>(store: store) {
      $0.copy { $0.activeBaseUrl = nil }
    }
    covers[.KAVITA] = KavitaCoverRepository(
      kavitaApiFactory: factory, kavitaCredentialStore: store, coverCacheResolver: input.covers)
    coverAccess[.KAVITA] = KavitaCoverAccess(credentialStore: store)
    comicPages[.KAVITA] = KavitaPageSource(
      kavitaApiFactory: factory, kavitaCredentialStore: store, remoteSourceConnectivityPolicy: input.policy,
      scope: input.scope, previewStore: input.previews, readerWorkCoordinator: input.work)
    let sizes = KavitaSeriesDownloadSize(factory: factory, store: store)
    seriesSizes[.KAVITA] = { try await sizes.of($0) }
    downloads[.KAVITA] = KavitaContentRepository(
      filesDirectory: input.config.applicationSupport, kavitaApiFactory: factory,
      kavitaCredentialStore: store, cacheInvalidationDispatcher: input.invalidations)
    progressSyncs[.KAVITA] = KavitaProgressSyncService(
      kavitaApiFactory: factory, kavitaCredentialStore: store, readerSessionStore: input.sessions,
      nowEpochMillis: input.config.clock)
    descriptions[.KAVITA] = KavitaBookDescriptionSource(kavitaApiFactory: factory, kavitaCredentialStore: store)
    journalPushers[.KAVITA] = KavitaSourceJournalPusher(
      sessionClient: .init(kavitaApiFactory: factory, kavitaCredentialStore: store),
      journalRepository: input.journal)
    serverLists[.KAVITA] = input.shelves(
      KavitaReadingListClientAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store),
      KavitaCollectionClientAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store))
    wantToRead = KavitaWantToReadAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)
  }
}
