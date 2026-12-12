import CoreModel
import Foundation
import Synchronization

public protocol AccessTokenStoredSession: StoredSourceSession {
  var accessToken: String { get }
  var refreshToken: String? { get }
}

public final class AccessTokenSessionRequestRunner<Session: AccessTokenStoredSession, Api: Sendable>: Sendable {
  private let credentialStore: any SourceSessionStore<Session>
  private let isUnauthorized: @Sendable (any Error) -> Bool
  private let refreshSession: @Sendable (Api, Session) async throws -> Session
  private let wantsEarlyRenewal: @Sendable (Session) -> Bool
  private let nowEpochMillis: @Sendable () -> Int64
  private let tokenRefreshMutex = AsyncMutex()
  private let lastEarlyRenewalAtEpochMillis = Mutex<Int64?>(nil)

  public init(
    credentialStore: any SourceSessionStore<Session>,
    isUnauthorized: @escaping @Sendable (any Error) -> Bool,
    refreshSession: @escaping @Sendable (Api, Session) async throws -> Session,
    wantsEarlyRenewal: @escaping @Sendable (Session) -> Bool = { _ in false },
    nowEpochMillis: @escaping @Sendable () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }
  ) {
    self.credentialStore = credentialStore; self.isUnauthorized = isUnauthorized
    self.refreshSession = refreshSession; self.wantsEarlyRenewal = wantsEarlyRenewal
    self.nowEpochMillis = nowEpochMillis
  }
  public func run<T: Sendable>(api: Api, session: Session,
                              block: @Sendable (Session) async throws -> T) async throws -> T {
    let activeSession = try await renewEarlyIfDue(api: api, session: session)
    do { return try await block(activeSession) }
    catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      guard isUnauthorized(error) else { throw error }
      return try await block(refreshSessionAfterUnauthorized(api: api, session: activeSession))
    }
  }
  private func renewEarlyIfDue(api: Api, session: Session) async throws -> Session {
    guard wantsEarlyRenewal(session) else { return session }
    let now = nowEpochMillis()
    if let last = lastEarlyRenewalAtEpochMillis.withLock({ $0 }), now &- last < 3_600_000 {
      return session
    }
    return try await tokenRefreshMutex.withLock { [self] in
      let current = credentialStore.sessionFlow.value ?? session
      if !textEquals(current.accessToken, session.accessToken) || !wantsEarlyRenewal(current) { return current }
      lastEarlyRenewalAtEpochMillis.withLock { $0 = now }
      do {
        let refreshed = try await refreshSession(api, current)
        try await credentialStore.save(session: refreshed)
        return refreshed
      } catch {
        if isCancellation(error) { throw CancellationError() }
        try Task.checkCancellation()
        return current
      }
    }
  }
  private func refreshSessionAfterUnauthorized(api: Api, session: Session) async throws -> Session {
    try await tokenRefreshMutex.withLock { [self] in
      let current = credentialStore.sessionFlow.value ?? session
      if !textEquals(current.accessToken, session.accessToken) { return current }
      let refreshed = try await refreshSession(api, current)
      try await credentialStore.save(session: refreshed)
      return refreshed
    }
  }
}
