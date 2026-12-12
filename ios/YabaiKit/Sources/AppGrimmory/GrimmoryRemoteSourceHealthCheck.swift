import AppCore
import CoreModel
import DataGrimmory
import DataRepository

public final class GrimmoryRemoteSourceHealthCheck: RemoteSourceHealthCheck {
  public let sourceType = SourceType.GRIMMORY
  private let factory: any GrimmoryApiFactory
  private let store: any SourceSessionStore<GrimmoryStoredSession>

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory, grimmoryCredentialStore: any GrimmoryCredentialStore
  ) {
    factory = grimmoryApiFactory
    store = grimmoryCredentialStore.sessionStore
  }

  public func check() async throws -> RemoteSourceHealthCheckResult {
    guard let session = store.sessionFlow.value else { return .notConfigured }
    try await runWithStoredSessionAddressFailover(
      sessionStore: store, session: session, createApi: { factory.create(baseUrl: $0) }
    ) { (api: any GrimmoryApi, active: GrimmoryStoredSession) -> Void in
      let fresh = try await api.refreshSession(refreshToken: active.requiredRefreshToken)
      try await store.save(session: active.withTokens(fresh))
    }
    return .online
  }
}
