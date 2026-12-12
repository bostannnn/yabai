import CoreModel
import DataGrimmory
import DataRepository

typealias GrimmoryTokenRefreshResult<T: Sendable> = TokenRefreshResult<T, GrimmorySession>

extension GrimmoryApi {
  var tokenRenewal: TokenRenewal<GrimmorySession> {
    TokenRenewal(
      isUnauthorized: { $0 is GrimmoryUnauthorizedException },
      refreshSession: { try await self.refreshSession(refreshToken: $0) },
      tokensOf: { ($0.accessToken, $0.refreshToken) })
  }

  func runWithTokenRefresh<T: Sendable>(
    initialAccessToken: String, initialRefreshToken: String?,
    block: @Sendable (String) async throws -> T
  ) async throws -> GrimmoryTokenRefreshResult<T> {
    try await tokenRenewal.run(
      accessToken: initialAccessToken, refreshToken: initialRefreshToken, block: block)
  }
}

extension GrimmoryStoredSession {
  func withTokens(_ session: GrimmorySession) -> Self {
    copy {
      $0.accessToken = session.accessToken
      $0.requiredRefreshToken = session.refreshToken
    }
  }
}

final class GrimmoryStoredSessionRequestRunner: Sendable {
  private let runner: AccessTokenSessionRequestRunner<GrimmoryStoredSession, any GrimmoryApi>

  init(credentialStore: any SourceSessionStore<GrimmoryStoredSession>) {
    runner = AccessTokenSessionRequestRunner(
      credentialStore: credentialStore, isUnauthorized: { $0 is GrimmoryUnauthorizedException },
      refreshSession: { api, session in
        try await session.withTokens(api.refreshSession(refreshToken: session.requiredRefreshToken))
      })
  }

  func run<T: Sendable>(
    api: any GrimmoryApi, session: GrimmoryStoredSession,
    block: @Sendable (String) async throws -> T
  ) async throws -> T {
    try await runner.run(api: api, session: session) { try await block($0.accessToken) }
  }
}

struct GrimmorySessionRequests: Sendable {
  let factory: any GrimmoryApiFactory
  let store: any SourceSessionStore<GrimmoryStoredSession>
  private let runner: GrimmoryStoredSessionRequestRunner

  init(_ factory: any GrimmoryApiFactory, _ store: any GrimmoryCredentialStore) {
    self.factory = factory
    self.store = store.sessionStore
    runner = GrimmoryStoredSessionRequestRunner(credentialStore: store.sessionStore)
  }

  func run<T: Sendable>(
    _ session: GrimmoryStoredSession,
    _ block: @Sendable (any GrimmoryApi, String) async throws -> T
  ) async throws -> T {
    try await runWithStoredSessionAddressFailover(
      sessionStore: store, session: session, createApi: { factory.create(baseUrl: $0) }
    ) { api, active in
      try await runner.run(api: api, session: active) { try await block(api, $0) }
    }
  }
}

// Open the refined existential before passing it to the generic repository contracts.
extension GrimmoryCredentialStore {
  var sessionStore: any SourceSessionStore<GrimmoryStoredSession> { self }
}
