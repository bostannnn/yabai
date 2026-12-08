import CoreModel

public struct StoredSessionFields: Hashable, Sendable {
  public let displayName: String
  public let baseUrl: String
  public let backupBaseUrl: String?
  public let activeBaseUrl: String?
  public let username: String
  public let accessToken: String
  public let refreshToken: String?
  private var literalFields: [[UInt16]?] {
    [displayName, baseUrl, backupBaseUrl, activeBaseUrl, username, accessToken, refreshToken].map { $0.map(textKey) }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.literalFields == rhs.literalFields }
  public func hash(into hasher: inout Hasher) { hasher.combine(literalFields) }
  public init(displayName: String, baseUrl: String, backupBaseUrl: String?, activeBaseUrl: String?,
              username: String, accessToken: String, refreshToken: String?) {
    self.displayName = displayName; self.baseUrl = baseUrl; self.backupBaseUrl = backupBaseUrl
    self.activeBaseUrl = activeBaseUrl; self.username = username
    self.accessToken = accessToken; self.refreshToken = refreshToken
  }
}

/// Composition point for per-server stores: closures replace Kotlin's protected overrides.
public struct KeychainCredentialStore<Session: AccessTokenStoredSession>: SourceSessionStore {
  private let store: KeychainSourceSessionStore<Session>
  public init(
    storage: any SessionSecureStorage, account: String, sourceName: String,
    sessionFrom: @escaping (StoredSessionFields, (_ key: String) -> String?) throws -> Session?,
    extraFields: @escaping @Sendable (Session) -> [String: String?] = { _ in [:] }
  ) {
    store = KeychainSourceSessionStore(
      storage: storage, account: account,
      saveErrorMessage: "Unable to save \(sourceName) credentials.",
      clearErrorMessage: "Unable to clear \(sourceName) credentials.",
      readSession: { decrypt in
        guard let displayName = decrypt(CredentialKeys.displayName),
              let baseUrl = decrypt(CredentialKeys.baseUrl),
              let username = decrypt(CredentialKeys.username),
              let accessToken = decrypt(CredentialKeys.accessToken) else { return nil }
        return try sessionFrom(StoredSessionFields(
          displayName: displayName, baseUrl: baseUrl, backupBaseUrl: decrypt(CredentialKeys.backupBaseUrl),
          activeBaseUrl: decrypt(CredentialKeys.activeBaseUrl), username: username,
          accessToken: accessToken, refreshToken: decrypt(CredentialKeys.refreshToken)), decrypt)
      },
      writeSession: { session in
        let fields: [String: String?] = [
          CredentialKeys.displayName: session.displayName, CredentialKeys.baseUrl: session.baseUrl,
          CredentialKeys.backupBaseUrl: session.backupBaseUrl, CredentialKeys.activeBaseUrl: session.activeBaseUrl,
          CredentialKeys.username: session.username, CredentialKeys.accessToken: session.accessToken,
          CredentialKeys.refreshToken: session.refreshToken,
        ]
        return fields.merging(extraFields(session)) { _, extra in extra }
      })
  }
  public var sessionFlow: CurrentValueFlow<Session?> { store.sessionFlow }
  public func save(session: Session) async throws { try await store.save(session: session) }
  public func clear() async throws { try await store.clear() }
}
private enum CredentialKeys {
  static let displayName = "display_name"
  static let baseUrl = "base_url"
  static let backupBaseUrl = "backup_base_url"
  static let activeBaseUrl = "active_base_url"
  static let username = "username"
  static let accessToken = "access_token"
  static let refreshToken = "refresh_token"
}
