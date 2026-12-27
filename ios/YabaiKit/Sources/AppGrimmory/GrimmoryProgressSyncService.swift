import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureReaderCore

public final class GrimmoryProgressSyncService: SourceProgressSync {
  public let sourceType = SourceType.GRIMMORY
  private let requests: GrimmorySessionRequests
  private let readerSessionStore: any ReaderSessionStore
  private let progressSyncStore: ReaderSessionProgressStoreAdapter
  private let nowEpochMillis: @Sendable () -> Int64

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory,
    grimmoryCredentialStore: any GrimmoryCredentialStore,
    readerSessionStore: any ReaderSessionStore,
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    requests = GrimmorySessionRequests(grimmoryApiFactory, grimmoryCredentialStore)
    self.readerSessionStore = readerSessionStore
    progressSyncStore = ReaderSessionProgressStoreAdapter(readerSessionStore: readerSessionStore)
    self.nowEpochMillis = nowEpochMillis
  }

  public func completesSyncImmediately(item: ReadableItem) -> Bool {
    !supports(item: item) || requests.store.activeSessionFor(item: item) == nil || item.remoteId == nil
  }

  public func syncItem(item: ReadableItem) async throws {
    guard supports(item: item), let session = requests.store.activeSessionFor(item: item),
      let remoteId = item.remoteId
    else { return }
    let pull = progressSyncStore.forRemotePull()
    guard
      let entry = try await requests.run(
        session,
        { api, token in
          try await api.getBookEntry(accessToken: token, bookId: remoteId)
        })
    else { return }
    try Task.checkCancellation()
    applyRemoteProgressSyncDecision(
      store: pull, item: entry.item, pageCount: entry.item.pageCount,
      decision: decideRemoteProgressSync(
        local: pull.getProgress(item: entry.item),
        remote: entry.progress,
        nowEpochMillis: nowEpochMillis(), missingRemoteClearsLocal: entry.isExplicitUnreadReset,
        remoteClearOverridesLocal: false))
  }

  public func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure]
  {
    let store: any SourceSessionStore<GrimmoryStoredSession> = requests.store
    guard let session = store.sessionFlow.value else { return [] }
    let batch = items.forActiveGrimmoryServer(session)
    guard !batch.isEmpty else { return [] }
    return try await runWithStoredSessionAddressFailover(
      sessionStore: store, session: session, createApi: { requests.factory.create(baseUrl: $0) }
    ) { (api: any GrimmoryApi, active: GrimmoryStoredSession) -> [SourceProgressSyncFailure] in
      let renewal = TokenRenewal<GrimmorySession>(
        isUnauthorized: api.tokenRenewal.isUnauthorized,
        refreshSession: { refresh in
          let saved = try await store.update(for: active) { current in
            guard textEquals(current.requiredRefreshToken, refresh) else { return nil }
            return try await current.withTokens(api.refreshSession(refreshToken: refresh))
          }
          guard let saved else { throw GrimmoryUnauthorizedException() }
          return GrimmorySession(accessToken: saved.accessToken, refreshToken: saved.requiredRefreshToken)
        }, tokensOf: api.tokenRenewal.tokensOf)
      let result = try await progressTokenRenewal.withValue(renewal) {
        try await pushDirtyGrimmoryProgress(
          api: api, initialAccessToken: active.accessToken, initialRefreshToken: active.refreshToken,
          items: batch, readerSessionStore: readerSessionStore)
      }
      return result.value.map {
        SourceProgressSyncFailure(
          sourceType: sourceType, throwable: $0,
          blocksDependentArtifacts: isRemoteServerAddressRetryableFailure($0)
            || $0 is GrimmoryUnauthorizedException)
      }
    }
  }
}
