import AppCore
import CoreModel
import DataKavita
import DataRepository

public final class KavitaRemoteSourceHealthCheck: RemoteSourceHealthCheck {
  public let sourceType = SourceType.KAVITA
  private let factory: any KavitaApiFactory
  private let store: any SourceSessionStore<KavitaStoredSession>

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore
  ) {
    factory = kavitaApiFactory
    store = kavitaCredentialStore.sessionStore
  }

  public func check() async throws -> RemoteSourceHealthCheckResult {
    guard let session = store.sessionFlow.value else { return .notConfigured }
    try await runWithStoredSessionAddressFailover(
      sessionStore: store, session: session, createApi: { factory.create(baseUrl: $0) }
    ) { (api: any KavitaApi, active: KavitaStoredSession) -> Void in
      do {
        _ = try await api.getLibraries(accessToken: active.accessToken)
      } catch is KavitaUnauthorizedException {
        try Task.checkCancellation()
        let renewed = try await api.renewSession(
          accessToken: active.accessToken, refreshToken: active.refreshToken, apiKey: active.apiKey)
        try await store.saveRenewedTokens(renewed: renewed, runSession: active)
      }
    }
    return .online
  }
}
