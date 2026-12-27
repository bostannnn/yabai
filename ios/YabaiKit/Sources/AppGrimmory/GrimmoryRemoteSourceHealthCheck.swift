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

  public func consumeStartupProbeBudget() -> Bool { false }

  public func beginCheck() -> RemoteSourceProbe<RemoteSourceHealthCheckResult> {
    guard let session = store.sessionFlow.value else { return .immediate(.notConfigured) }
    return .pending { [self] in try await check(session) }
  }

  private func check(_ session: GrimmoryStoredSession) async throws -> RemoteSourceHealthCheckResult {
    try await runWithStoredSessionAddressFailover(
      sessionStore: store, session: session, createApi: { factory.create(baseUrl: $0) }
    ) { (api: any GrimmoryApi, active: GrimmoryStoredSession) -> Void in
      try await store.update(for: active) { current in
        try await current.withTokens(api.refreshSession(refreshToken: current.requiredRefreshToken))
      }
    }
    return .online
  }
}
