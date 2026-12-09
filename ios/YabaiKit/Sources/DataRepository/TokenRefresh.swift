import CoreModel
import Synchronization

public struct TokenRefreshResult<Value: Sendable, Session: Sendable>: Sendable {
  public let value: Value
  public let accessToken: String
  public let refreshToken: String?
  public let refreshedSession: Session?
  public init(value: Value, accessToken: String, refreshToken: String?, refreshedSession: Session?) {
    self.value = value; self.accessToken = accessToken
    self.refreshToken = refreshToken; self.refreshedSession = refreshedSession
  }
}
extension TokenRefreshResult: Equatable where Value: Equatable, Session: Equatable {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.value == rhs.value && textEquals(lhs.accessToken, rhs.accessToken) &&
      lhs.refreshToken.map(textKey) == rhs.refreshToken.map(textKey) && lhs.refreshedSession == rhs.refreshedSession
  }
}
extension TokenRefreshResult: Hashable where Value: Hashable, Session: Hashable {
  public func hash(into hasher: inout Hasher) {
    hasher.combine(value); hasher.combine(textKey(accessToken))
    hasher.combine(refreshToken.map(textKey)); hasher.combine(refreshedSession)
  }
}

public func runWithTokenRefresh<T: Sendable, Session: Sendable>(
  initialAccessToken: String, initialRefreshToken: String?,
  isUnauthorized: @Sendable (any Error) -> Bool,
  refreshSession: @Sendable (String) async throws -> Session,
  tokensOf: @Sendable (Session) -> (String, String?),
  block: @Sendable (String) async throws -> T
) async throws -> TokenRefreshResult<T, Session> {
  do {
    return try await TokenRefreshResult(value: block(initialAccessToken), accessToken: initialAccessToken,
                                       refreshToken: initialRefreshToken, refreshedSession: nil)
  } catch is CancellationError { throw CancellationError() }
  catch {
    try Task.checkCancellation()
    guard isUnauthorized(error), let refresh = nonblank(initialRefreshToken) else { throw error }
    let session = try await refreshSession(refresh)
    let (access, nextRefresh) = tokensOf(session)
    return try await TokenRefreshResult(value: block(access), accessToken: access,
                                       refreshToken: nextRefresh, refreshedSession: session)
  }
}
public struct TokenRenewal<Session: Sendable>: Sendable {
  public let isUnauthorized: @Sendable (any Error) -> Bool
  public let refreshSession: @Sendable (String) async throws -> Session
  public let tokensOf: @Sendable (Session) -> (String, String?)
  public init(isUnauthorized: @escaping @Sendable (any Error) -> Bool,
              refreshSession: @escaping @Sendable (String) async throws -> Session,
              tokensOf: @escaping @Sendable (Session) -> (String, String?)) {
    self.isUnauthorized = isUnauthorized; self.refreshSession = refreshSession; self.tokensOf = tokensOf
  }
  public func run<T: Sendable>(accessToken: String, refreshToken: String?,
                              block: @Sendable (String) async throws -> T) async throws -> TokenRefreshResult<T, Session> {
    try await runWithTokenRefresh(initialAccessToken: accessToken, initialRefreshToken: refreshToken,
                                 isUnauthorized: isUnauthorized, refreshSession: refreshSession,
                                 tokensOf: tokensOf, block: block)
  }
}
public final class RefreshingTokens<Session: Sendable>: Sendable {
  private struct State: Sendable {
    var accessToken: String
    var refreshToken: String?
    var latestSession: Session?
  }
  private let state: Mutex<State>
  private let mutex = AsyncMutex()
  private let renewal: TokenRenewal<Session>
  public init(accessToken: String, refreshToken: String?, renewal: TokenRenewal<Session>) {
    state = Mutex(State(accessToken: accessToken, refreshToken: refreshToken))
    self.renewal = renewal
  }
  public func run<T: Sendable>(block: @Sendable (String) async throws -> T) async throws -> T {
    try await mutex.withLock { [self] in
      let current = state.withLock { $0 }
      let result = try await renewal.run(accessToken: current.accessToken, refreshToken: current.refreshToken, block: block)
      state.withLock {
        $0.accessToken = result.accessToken; $0.refreshToken = result.refreshToken
        $0.latestSession = result.refreshedSession ?? $0.latestSession
      }
      return result.value
    }
  }
  public func result<T: Sendable>(value: T) -> TokenRefreshResult<T, Session> {
    state.withLock {
      TokenRefreshResult(value: value, accessToken: $0.accessToken,
                         refreshToken: $0.refreshToken, refreshedSession: $0.latestSession)
    }
  }
}
