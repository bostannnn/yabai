import CoreModel

public struct AppProgressSyncNotice: Hashable, Sendable {
  public var id: Int64
  public var message: String
  public var isError: Bool
  public var reason: String?
  public var canRetry: Bool

  public init(
    id: Int64, message: String, isError: Bool = true, reason: String? = nil, canRetry: Bool = true
  ) {
    self.id = id
    self.message = message
    self.isError = isError
    self.reason = reason
    self.canRetry = canRetry
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.id == rhs.id && textEquals(lhs.message, rhs.message) && lhs.isError == rhs.isError
      && lhs.reason.map(textKey) == rhs.reason.map(textKey) && lhs.canRetry == rhs.canRetry
  }
}
