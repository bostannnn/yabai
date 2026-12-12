import CoreModel
import DataRepository

public struct GrimmoryStoredSession: AccessTokenStoredSession, AddressedSession, Hashable,
  ModelCopying
{
  public let sourceType = SourceType.GRIMMORY
  public var displayName: String
  public var baseUrl: String
  public var backupBaseUrl: String?
  public var activeBaseUrl: String?
  public var username: String
  public var accessToken: String
  // The shared protocol exposes String?, but a Grimmory sign-in always has a refresh token.
  var requiredRefreshToken: String
  public var refreshToken: String? { requiredRefreshToken }

  public init(
    displayName: String, baseUrl: String, backupBaseUrl: String? = nil,
    activeBaseUrl: String? = nil,
    username: String, accessToken: String, refreshToken: String
  ) {
    self.displayName = displayName
    self.baseUrl = baseUrl
    self.backupBaseUrl = backupBaseUrl
    self.activeBaseUrl = activeBaseUrl
    self.username = username
    self.accessToken = accessToken
    self.requiredRefreshToken = refreshToken
  }

  public func withActiveBaseUrl(_ activeBaseUrl: String) -> Self {
    copy { $0.activeBaseUrl = activeBaseUrl }
  }

  private var literalFields: [[UInt16]?] {
    [
      displayName, baseUrl, backupBaseUrl, activeBaseUrl, username, accessToken, refreshToken,
    ]
    .map { $0.map(textKey) }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.literalFields == rhs.literalFields }
  public func hash(into hasher: inout Hasher) { hasher.combine(literalFields) }
}

public protocol GrimmoryCredentialStore: SourceSessionStore where Session == GrimmoryStoredSession {
}
