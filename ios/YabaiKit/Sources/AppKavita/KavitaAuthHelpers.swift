import CoreModel
import DataKavita
import DataRepository
import Synchronization

final class KavitaRunTokens: Sendable {
  private let api: any KavitaApi
  private let isNewSignIn: Bool
  private let onRenewed: @Sendable (KavitaSession) async throws -> Void
  private let renewalLock = AsyncMutex()
  private let state: Mutex<(current: KavitaSession, renewed: KavitaSession?)>

  init(
    api: any KavitaApi, initial: KavitaSession, isNewSignIn: Bool = false,
    onRenewed: @escaping @Sendable (KavitaSession) async throws -> Void = { _ in }
  ) {
    self.api = api
    self.isNewSignIn = isNewSignIn
    self.onRenewed = onRenewed
    state = Mutex((initial, nil))
  }

  var current: KavitaSession { state.withLock { $0.current } }
  var sessionToSave: KavitaSession? { state.withLock { isNewSignIn ? $0.current : $0.renewed } }

  func run<T: Sendable>(_ block: @Sendable (String, String?) async throws -> T) async throws -> T {
    let used = current
    do {
      return try await block(used.accessToken, used.apiKey)
    } catch is KavitaUnauthorizedException {
      try Task.checkCancellation()
      let fresh = try await renewalLock.withLock { [self] in
        let latest = current
        guard textEquals(latest.accessToken, used.accessToken) else { return latest }
        return try await renew(from: latest)
      }
      return try await block(fresh.accessToken, fresh.apiKey)
    }
  }

  func renewIfAging(nowEpochMillis: Int64 = currentEpochMillis()) async throws {
    guard
      kavitaAccessTokenWantsRenewal(
        accessToken: current.accessToken, nowEpochMillis: nowEpochMillis)
    else { return }
    do {
      try await renewalLock.withLock { [self] in
        let latest = current
        if kavitaAccessTokenWantsRenewal(
          accessToken: latest.accessToken, nowEpochMillis: nowEpochMillis)
        {
          _ = try await renew(from: latest)
        }
      }
    } catch {
      if isCancellation(error) { throw CancellationError() }
      // A still-valid pair can be retried on rejection.
      try Task.checkCancellation()
    }
  }

  private func renew(from session: KavitaSession) async throws -> KavitaSession {
    let fresh = try await api.renewSession(
      accessToken: session.accessToken, refreshToken: session.refreshToken, apiKey: session.apiKey)
    state.withLock { $0 = (fresh, fresh) }
    try await onRenewed(fresh)
    return fresh
  }
}

final class KavitaStoredSessionRequestRunner: Sendable {
  private let runner: AccessTokenSessionRequestRunner<KavitaStoredSession, any KavitaApi>

  init(
    credentialStore: any SourceSessionStore<KavitaStoredSession>,
    nowEpochMillis: @escaping @Sendable () -> Int64 = currentEpochMillis
  ) {
    runner = AccessTokenSessionRequestRunner(
      credentialStore: credentialStore, isUnauthorized: { $0 is KavitaUnauthorizedException },
      refreshSession: { api, session in
        try await session.withTokens(
          api.renewSession(
            accessToken: session.accessToken, refreshToken: session.refreshToken,
            apiKey: session.apiKey))
      },
      wantsEarlyRenewal: {
        kavitaAccessTokenWantsRenewal(accessToken: $0.accessToken, nowEpochMillis: nowEpochMillis())
      }, nowEpochMillis: nowEpochMillis)
  }

  func run<T: Sendable>(
    api: any KavitaApi, session: KavitaStoredSession,
    block: @Sendable (String, String?) async throws -> T
  ) async throws -> T {
    try await runner.run(api: api, session: session) { try await block($0.accessToken, $0.apiKey) }
  }
}

extension KavitaStoredSession {
  func toKavitaSession() -> KavitaSession {
    KavitaSession(accessToken: accessToken, refreshToken: refreshToken, apiKey: apiKey)
  }

  func withTokens(_ session: KavitaSession) -> Self {
    copy {
      $0.accessToken = session.accessToken
      $0.refreshToken = session.refreshToken ?? refreshToken
      $0.apiKey = session.apiKey ?? apiKey
    }
  }
}

/// Each adapter owns its own request runner, including its early-renewal cooldown.
struct KavitaSessionRequests: Sendable {
  let factory: any KavitaApiFactory
  let store: any SourceSessionStore<KavitaStoredSession>
  private let runner: KavitaStoredSessionRequestRunner

  init(_ factory: any KavitaApiFactory, _ store: any KavitaCredentialStore) {
    self.factory = factory
    self.store = store.sessionStore
    runner = KavitaStoredSessionRequestRunner(credentialStore: store.sessionStore)
  }

  func run<T: Sendable>(
    _ session: KavitaStoredSession,
    _ block: @Sendable (any KavitaApi, String, String?) async throws -> T
  ) async throws -> T {
    try await runWithStoredSessionAddressFailover(
      sessionStore: store, session: session, createApi: { factory.create(baseUrl: $0) }
    ) { api, active in
      try await runner.run(api: api, session: active) { try await block(api, $0, $1) }
    }
  }
}

// Open the refined existential before passing it to the generic repository contracts.
extension KavitaCredentialStore {
  var sessionStore: any SourceSessionStore<KavitaStoredSession> { self }
}
