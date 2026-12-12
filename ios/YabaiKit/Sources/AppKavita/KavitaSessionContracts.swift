import CoreModel
import DataRepository

public struct KavitaStoredSession: AccessTokenStoredSession, AddressedSession, Hashable,
  ModelCopying
{
  public let sourceType = SourceType.KAVITA
  public var displayName: String
  public var baseUrl: String
  public var backupBaseUrl: String?
  public var activeBaseUrl: String?
  public var username: String
  public var accessToken: String
  public var refreshToken: String?
  public var apiKey: String?

  public init(
    displayName: String, baseUrl: String, backupBaseUrl: String? = nil,
    activeBaseUrl: String? = nil,
    username: String, accessToken: String, refreshToken: String?, apiKey: String?
  ) {
    self.displayName = displayName
    self.baseUrl = baseUrl
    self.backupBaseUrl = backupBaseUrl
    self.activeBaseUrl = activeBaseUrl
    self.username = username
    self.accessToken = accessToken
    self.refreshToken = refreshToken
    self.apiKey = apiKey
  }

  public func withActiveBaseUrl(_ activeBaseUrl: String) -> Self {
    copy { $0.activeBaseUrl = activeBaseUrl }
  }

  private var literalFields: [[UInt16]?] {
    [
      displayName, baseUrl, backupBaseUrl, activeBaseUrl, username, accessToken, refreshToken,
      apiKey,
    ]
    .map { $0.map(textKey) }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.literalFields == rhs.literalFields }
  public func hash(into hasher: inout Hasher) { hasher.combine(literalFields) }
}

public protocol KavitaCredentialStore: SourceSessionStore where Session == KavitaStoredSession {}
