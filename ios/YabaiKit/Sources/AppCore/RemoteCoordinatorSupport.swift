import CoreModel
import DataRepository

public struct RemoteConnectionInput<Session: StoredSourceSession>: Equatable, Sendable {
  public var displayName: String
  public var baseUrl: String
  public var backupBaseUrl: String?
  public var activeBaseUrl: String?
  public var username: String
  public var password: String?
  public var savedSession: Session?
  public var cleartextWarningMessage: String?

  public init(
    displayName: String, baseUrl: String, backupBaseUrl: String?, activeBaseUrl: String?,
    username: String, password: String?, savedSession: Session?, cleartextWarningMessage: String?
  ) {
    self.displayName = displayName
    self.baseUrl = baseUrl
    self.backupBaseUrl = backupBaseUrl
    self.activeBaseUrl = activeBaseUrl
    self.username = username
    self.password = password
    self.savedSession = savedSession
    self.cleartextWarningMessage = cleartextWarningMessage
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.displayName, rhs.displayName) && textEquals(lhs.baseUrl, rhs.baseUrl)
      && lhs.backupBaseUrl.map(textKey) == rhs.backupBaseUrl.map(textKey)
      && lhs.activeBaseUrl.map(textKey) == rhs.activeBaseUrl.map(textKey)
      && textEquals(lhs.username, rhs.username)
      && lhs.password.map(textKey) == rhs.password.map(textKey)
      && lhs.savedSession == rhs.savedSession
      && lhs.cleartextWarningMessage.map(textKey) == rhs.cleartextWarningMessage.map(textKey)
  }
}

public enum RemoteConnectionInputPreparation<Connection, Session: StoredSourceSession> {
  case invalid(connection: Connection)
  case ready(input: RemoteConnectionInput<Session>)
}

extension RemoteConnectionInputPreparation: Equatable where Connection: Equatable {}
extension RemoteConnectionInputPreparation: Sendable where Connection: Sendable {}

public enum StoredSessionRefreshInputPreparation<Connection, Session: StoredSourceSession> {
  case invalid(connection: Connection)
  case missingSession
  case ready(connection: Connection, session: Session, cleartextWarningMessage: String?)
}

extension StoredSessionRefreshInputPreparation: Sendable where Connection: Sendable {}
extension StoredSessionRefreshInputPreparation: Equatable where Connection: Equatable {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.invalid(let a), .invalid(let b)): return a == b
    case (.missingSession, .missingSession): return true
    case (.ready(let ac, let asession, let aw), .ready(let bc, let bsession, let bw)):
      return ac == bc && asession == bsession && aw.map(textKey) == bw.map(textKey)
    default: return false
    }
  }
}

public func refreshedRemoteConnectionState<Connection, Session: StoredSourceSession>(
  connection: Connection, baseUrl: String, backupBaseUrl: String, username: String,
  copyHasStoredSession: (Connection, Bool) -> Connection,
  matchingStoredSession: (String, String?, String) -> Session?
) -> Connection {
  guard let normalizedBaseUrl = normalizeServerBaseUrl(baseUrl: baseUrl) else {
    return copyHasStoredSession(connection, false)
  }
  let normalizedBackupBaseUrl = normalizeOptionalServerBaseUrl(baseUrl: backupBaseUrl)
  let normalizedUsername = trimmed(username)
  guard nonblank(normalizedUsername) != nil else { return copyHasStoredSession(connection, false) }
  return copyHasStoredSession(
    connection,
    matchingStoredSession(normalizedBaseUrl, normalizedBackupBaseUrl, normalizedUsername) != nil)
}

public func refreshedRemoteConnectionState<Connection, Session: StoredSourceSession>(
  connection: Connection, baseUrl: String, username: String,
  copyHasStoredSession: (Connection, Bool) -> Connection,
  matchingStoredSession: (String, String) -> Session?
) -> Connection {
  refreshedRemoteConnectionState(
    connection: connection, baseUrl: baseUrl, backupBaseUrl: "", username: username,
    copyHasStoredSession: copyHasStoredSession,
    matchingStoredSession: { baseUrl, _, username in matchingStoredSession(baseUrl, username) })
}

public func prepareRemoteConnectInput<Connection, Session: StoredSourceSession>(
  connection: Connection, displayName: String, baseUrl: String, backupBaseUrl: String,
  username: String, password: String,
  invalidConnection: (String) -> Connection,
  matchingStoredSession: (String, String?, String) -> Session?,
  missingRequiredFieldsMessage: String, missingCredentialMessage: String,
  validateSavedSession: (Session?, String?) -> String? = { _, _ in nil }
) -> RemoteConnectionInputPreparation<Connection, Session> {
  let normalizedBaseUrl: String
  let primaryWarning: String?
  switch validateServerBaseUrl(baseUrl: baseUrl) {
  case .valid(let url, let warning):
    normalizedBaseUrl = url
    primaryWarning = warning
  case .invalid(let message): return .invalid(connection: invalidConnection(message))
  }
  let normalizedBackupBaseUrl: String?
  let backupWarning: String?
  switch validateOptionalServerBaseUrl(baseUrl: backupBaseUrl) {
  case .valid(let url, let warning):
    normalizedBackupBaseUrl = url
    backupWarning = warning
  case .invalid(let message): return .invalid(connection: invalidConnection(message))
  case nil:
    normalizedBackupBaseUrl = nil
    backupWarning = nil
  }
  let normalizedDisplayName = trimmed(displayName)
  let normalizedUsername = trimmed(username)
  guard nonblank(normalizedDisplayName) != nil, nonblank(normalizedUsername) != nil else {
    return .invalid(connection: invalidConnection(missingRequiredFieldsMessage))
  }
  let normalizedPassword = nonblank(password)
  // Kotlin evaluates matchingStoredSession before takeIf, even when a password was entered.
  let matchedSession = matchingStoredSession(
    normalizedBaseUrl, normalizedBackupBaseUrl, normalizedUsername)
  let savedSession = normalizedPassword == nil ? matchedSession : nil
  guard normalizedPassword != nil || savedSession != nil else {
    return .invalid(connection: invalidConnection(missingCredentialMessage))
  }
  if let message = validateSavedSession(savedSession, normalizedPassword) {
    return .invalid(connection: invalidConnection(message))
  }
  let activeBaseUrl = savedSession?.activeBaseUrl.flatMap { active in
    ([normalizedBaseUrl] + [normalizedBackupBaseUrl].compactMap { $0 })
      .contains { textEquals(active, $0) } ? active : nil
  }
  return .ready(
    input: RemoteConnectionInput(
      displayName: normalizedDisplayName, baseUrl: normalizedBaseUrl,
      backupBaseUrl: normalizedBackupBaseUrl, activeBaseUrl: activeBaseUrl,
      username: normalizedUsername, password: normalizedPassword, savedSession: savedSession,
      cleartextWarningMessage: primaryWarning ?? backupWarning))
}

public func prepareRemoteConnectInput<Connection, Session: StoredSourceSession>(
  connection: Connection, displayName: String, baseUrl: String, username: String, password: String,
  invalidConnection: (String) -> Connection,
  matchingStoredSession: (String, String) -> Session?,
  missingRequiredFieldsMessage: String, missingCredentialMessage: String,
  validateSavedSession: (Session?, String?) -> String? = { _, _ in nil }
) -> RemoteConnectionInputPreparation<Connection, Session> {
  prepareRemoteConnectInput(
    connection: connection, displayName: displayName, baseUrl: baseUrl, backupBaseUrl: "",
    username: username, password: password, invalidConnection: invalidConnection,
    matchingStoredSession: { baseUrl, _, username in matchingStoredSession(baseUrl, username) },
    missingRequiredFieldsMessage: missingRequiredFieldsMessage,
    missingCredentialMessage: missingCredentialMessage, validateSavedSession: validateSavedSession)
}

public func connectionSuccessMessage(message: String, cleartextWarningMessage: String?) -> String {
  [message, cleartextWarningMessage].compactMap { $0 }.joined(separator: " ")
}

public func prepareRemoteRefreshInput<Connection, Session: StoredSourceSession>(
  connection: Connection, storedSession: Session?,
  restoreConnection: (Connection, Session) -> Connection,
  refreshedConnectionState: (Connection) -> Connection,
  invalidConnection: (Connection, String) -> Connection,
  validateStoredSession: (Session) -> String? = { _ in nil }
) -> StoredSessionRefreshInputPreparation<Connection, Session> {
  guard let session = storedSession else { return .missingSession }
  let restoredConnection = restoreConnection(connection, session)
  let primaryWarning: String?
  switch validateServerBaseUrl(baseUrl: session.baseUrl) {
  case .invalid(let message):
    return .invalid(connection: invalidConnection(restoredConnection, message))
  case .valid(_, let warning): primaryWarning = warning
  }
  let backupWarning: String?
  switch validateOptionalServerBaseUrl(baseUrl: session.backupBaseUrl ?? "") {
  case .invalid(let message):
    return .invalid(connection: invalidConnection(restoredConnection, message))
  case .valid(_, let warning): backupWarning = warning
  case nil: backupWarning = nil
  }
  if let message = validateStoredSession(session) {
    return .invalid(connection: invalidConnection(restoredConnection, message))
  }
  return .ready(
    connection: refreshedConnectionState(restoredConnection), session: session,
    cleartextWarningMessage: primaryWarning ?? backupWarning)
}

public func persistRemoteSession<StoredSession: StoredSourceSession, Session>(
  sessionStore: some SourceSessionStore<StoredSession>, session: Session?,
  fallbackSession: StoredSession?,
  displayName: String, baseUrl: String, backupBaseUrl: String?, activeBaseUrl: String?,
  username: String,
  toStoredSession: (Session, String, String, String?, String?, String) -> StoredSession,
  restoreFallbackSession: (StoredSession, String, String, String?, String?, String) -> StoredSession
) async throws {
  let storedSession: StoredSession?
  if let session {
    storedSession = toStoredSession(
      session, displayName, baseUrl, backupBaseUrl, activeBaseUrl, username)
  } else if let fallbackSession {
    // Use tokens renewed during the run, but only while the current session is still this account.
    let current = sessionStore.sessionFlow.value
    let currentSession =
      current.flatMap {
        $0.matchesServerIdentity(
          baseUrl: fallbackSession.baseUrl, backupBaseUrl: fallbackSession.backupBaseUrl,
          username: fallbackSession.username) ? $0 : nil
      } ?? fallbackSession
    storedSession = restoreFallbackSession(
      currentSession, displayName, baseUrl, backupBaseUrl, activeBaseUrl, username)
  } else {
    storedSession = nil
  }
  if let storedSession { try await sessionStore.save(session: storedSession) }
}

public func persistRemoteSession<StoredSession: StoredSourceSession, Session>(
  sessionStore: some SourceSessionStore<StoredSession>, session: Session?,
  fallbackSession: StoredSession?,
  displayName: String, baseUrl: String, username: String,
  toStoredSession: (Session, String, String, String) -> StoredSession,
  restoreFallbackSession: (StoredSession, String, String, String) -> StoredSession
) async throws {
  try await persistRemoteSession(
    sessionStore: sessionStore, session: session, fallbackSession: fallbackSession,
    displayName: displayName, baseUrl: baseUrl, backupBaseUrl: fallbackSession?.backupBaseUrl,
    activeBaseUrl: fallbackSession?.activeBaseUrl, username: username,
    toStoredSession: { session, name, url, _, _, username in
      toStoredSession(session, name, url, username)
    },
    restoreFallbackSession: { session, name, url, _, _, username in
      restoreFallbackSession(session, name, url, username)
    })
}

private func normalizeOptionalServerBaseUrl(baseUrl: String) -> String? {
  if case .valid(let url, _) = validateOptionalServerBaseUrl(baseUrl: baseUrl) { return url }
  return nil
}

private func validateOptionalServerBaseUrl(baseUrl: String) -> ServerBaseUrlValidation? {
  guard nonblank(baseUrl) != nil else { return nil }
  return validateServerBaseUrl(baseUrl: baseUrl)
}
