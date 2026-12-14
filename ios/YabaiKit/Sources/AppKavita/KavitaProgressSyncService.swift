import AppCore
import CoreModel
import DataKavita
import DataRepository
import FeatureReaderCore

public final class KavitaProgressSyncService: SourceProgressSync {
  public let sourceType = SourceType.KAVITA
  private let requests: KavitaSessionRequests
  private let readerSessionStore: any ReaderSessionStore
  private let progressSyncStore: ReaderSessionProgressStoreAdapter
  private let nowEpochMillis: @Sendable () -> Int64

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore,
    readerSessionStore: any ReaderSessionStore,
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    requests = KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore)
    self.readerSessionStore = readerSessionStore
    progressSyncStore = ReaderSessionProgressStoreAdapter(readerSessionStore: readerSessionStore)
    self.nowEpochMillis = nowEpochMillis
  }

  public func completesSyncImmediately(item: ReadableItem) -> Bool {
    !supports(item: item) || requests.store.activeSessionFor(item: item) == nil || item.remoteId == nil
  }

  public func syncItem(item: ReadableItem) async throws {
    guard supports(item: item), let session = requests.store.activeSessionFor(item: item),
      let chapterId = item.remoteId
    else { return }
    let pull = progressSyncStore.forRemotePull()
    let dto = try await requests.run(session) { api, token, _ in
      try await api.getProgress(accessToken: token, chapterId: chapterId)
    }
    try Task.checkCancellation()
    applyRemoteProgressSyncDecision(
      store: pull, item: item, pageCount: item.pageCount,
      decision: decideRemoteProgressSync(
        local: pull.getProgress(item: item),
        remote: dto.toReadingProgress(itemId: item.id, pageCount: item.pageCount),
        nowEpochMillis: nowEpochMillis(), missingRemoteClearsLocal: true,
        remoteClearOverridesLocal: false, localRefinesRemote: kavitaLocalRefinesRemote))
  }

  public func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure]
  {
    let store: any SourceSessionStore<KavitaStoredSession> = requests.store
    guard let session = store.sessionFlow.value else { return [] }
    let batch = items.forSource(.KAVITA)
    guard !batch.isEmpty else { return [] }
    return try await runWithStoredSessionAddressFailover(
      sessionStore: store, session: session, createApi: { requests.factory.create(baseUrl: $0) }
    ) { (api: any KavitaApi, active: KavitaStoredSession) -> [SourceProgressSyncFailure] in
      let tokens = KavitaRunTokens(
        api: api, initial: active.toKavitaSession(),
        onRenewed: {
          try await store.saveRenewedTokens(renewed: $0, runSession: active)
        })
      return try await pushDirtyKavitaProgress(
        api: api, tokens: tokens, items: batch, readerSessionStore: readerSessionStore,
        itemsAreWholeCatalog: false
      ).map {
        SourceProgressSyncFailure(
          sourceType: sourceType, throwable: $0,
          blocksDependentArtifacts: isRemoteServerAddressRetryableFailure($0)
            || $0 is KavitaUnauthorizedException)
      }
    }
  }
}
