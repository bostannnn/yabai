import AppCore
import AppGrimmory
import CoreModel
import DataGrimmory
import FeatureReaderComics

extension RemoteSourceContributions {
  mutating func addGrimmory(_ input: SourceInputs) {
    let store = KeychainGrimmoryCredentialStore(storage: input.storage)
    let factory = ClosureGrimmoryApiFactory { [http = input.http] in
      KtorGrimmoryApi(httpClient: http, baseUrl: $0)
    }
    let syncer = GrimmoryCatalogSyncService(
      grimmoryApiFactory: factory, remoteCatalogWriter: input.catalog, readerSessionStore: input.sessions,
      journalRepository: input.journal, nowEpochMillis: input.config.clock)
    let coordinator = AppGrimmoryCoordinator(
      grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: store, remoteSourceConnectivityPolicy: input.policy)
    remoteSources[.GRIMMORY] = AppGrimmoryRemoteSource(
      grimmoryCoordinator: coordinator, grimmoryCredentialStore: store)
    healthChecks[.GRIMMORY] = GrimmoryRemoteSourceHealthCheck(
      grimmoryApiFactory: factory, grimmoryCredentialStore: store)
    addressPreferences[.GRIMMORY] = SourceSessionServerAddressPreference<GrimmoryStoredSession>(store: store) {
      $0.copy { $0.activeBaseUrl = nil }
    }
    covers[.GRIMMORY] = GrimmoryCoverRepository(
      grimmoryApiFactory: factory, grimmoryCredentialStore: store, coverCacheResolver: input.covers)
    coverAccess[.GRIMMORY] = GrimmoryCoverAccess(credentialStore: store)
    documentReadCaches[.GRIMMORY] = GrimmoryDocumentReadCache(cache: .init(
      cacheDirectory: input.config.caches, grimmoryApiFactory: factory,
      grimmoryCredentialStore: store, remoteSourceConnectivityPolicy: input.policy))
    downloads[.GRIMMORY] = GrimmoryContentRepository(
      filesDirectory: input.config.applicationSupport, grimmoryApiFactory: factory,
      grimmoryCredentialStore: store, cacheInvalidationDispatcher: { [dispatcher = input.invalidations] in
        dispatcher.invalidate(itemId: $0)
      })
    progressSyncs[.GRIMMORY] = GrimmoryProgressSyncService(
      grimmoryApiFactory: factory, grimmoryCredentialStore: store, readerSessionStore: input.sessions,
      nowEpochMillis: input.config.clock)
    descriptions[.GRIMMORY] = GrimmoryBookDescriptionSource(
      grimmoryApiFactory: factory, grimmoryCredentialStore: store)
    journalPushers[.GRIMMORY] = GrimmorySourceJournalPusher(
      sessionClient: .init(grimmoryApiFactory: factory, grimmoryCredentialStore: store),
      journalRepository: input.journal)
    serverLists[.GRIMMORY] = input.shelves(
      GrimmoryMagicShelfClientAdapter(grimmoryApiFactory: factory, grimmoryCredentialStore: store),
      GrimmoryShelfClientAdapter(grimmoryApiFactory: factory, grimmoryCredentialStore: store))
  }
}
