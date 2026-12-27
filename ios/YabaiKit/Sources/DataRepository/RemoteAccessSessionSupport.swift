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
      guard let fresh = try await refreshSessionAfterUnauthorized(api: api, session: activeSession)
      else { throw error }
      return try await block(fresh)
    }
  }
  private func renewEarlyIfDue(api: Api, session: Session) async throws -> Session {
    guard wantsEarlyRenewal(session) else { return session }
    let now = nowEpochMillis()
    if let last = lastEarlyRenewalAtEpochMillis.withLock({ $0 }), now &- last < 3_600_000 {
      return session
    }
    do {
      return try await credentialStore.update(for: session) { [self] current in
        guard textEquals(current.accessToken, session.accessToken), wantsEarlyRenewal(current) else { return nil }
        lastEarlyRenewalAtEpochMillis.withLock { $0 = now }
        return try await refreshSession(api, current)
      } ?? session
    } catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
      return session
    }
  }
  private func refreshSessionAfterUnauthorized(api: Api, session: Session) async throws -> Session? {
    // A caller without a saved session can still retry, but must never restore a signed-out store.
    if credentialStore.sessionFlow.value == nil { return try await refreshSession(api, session) }
    return try await credentialStore.update(for: session) { [self] current in
      guard textEquals(current.accessToken, session.accessToken) else { return nil }
      return try await refreshSession(api, current)
    }
  }
}
