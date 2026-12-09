import CoreModel
import Foundation

// Port of StumpGraphQlResponseHandling.kt.
public struct StumpGraphQlErrorDetail: Hashable, Sendable {
  public var message: String
  public var path: [String]
  public var extensionCode: String?
  public init(message: String, path: [String] = [], extensionCode: String? = nil) {
    self.message = message
    self.path = path
    self.extensionCode = extensionCode
  }
  public var displayMessage: String {
    path.isEmpty ? message : path.joined(separator: ".") + ": " + message
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.message, rhs.message) && lhs.path.map(textKey) == rhs.path.map(textKey)
      && lhs.extensionCode.map(textKey) == rhs.extensionCode.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(message))
    hasher.combine(path.map(textKey))
    hasher.combine(extensionCode.map(textKey))
  }
  fileprivate var isUnauthorized: Bool {
    isUnauthorizedGraphQlMessage(message)
      || (extensionCode.map(isUnauthorizedGraphQlExtensionCode) ?? false)
  }
}
public struct StumpGraphQlException: Error, LocalizedError {
  public let errors: [StumpGraphQlErrorDetail]
  public init(errors: [StumpGraphQlErrorDetail]) { self.errors = errors }
  public var message: String { errors.first?.displayMessage ?? "Stump GraphQL request failed." }
  public var errorDescription: String? { message }
}
public struct StumpGraphQlDecodedResponse: Hashable, Sendable {
  public let data: StumpJSON
  public let errors: [StumpGraphQlErrorDetail]
}
extension StumpGraphQlResponseDto {
  public func requireGraphQlData(allowPartialData: Bool = false) throws
    -> StumpGraphQlDecodedResponse
  {
    let details = try (errors ?? []).compactMap { try $0.toDetail() }
    if details.contains(where: \.isUnauthorized) { throw StumpUnauthorizedException() }
    if !details.isEmpty && !allowPartialData { throw StumpGraphQlException(errors: details) }
    if let data { return StumpGraphQlDecodedResponse(data: data, errors: details) }
    if !details.isEmpty { throw StumpGraphQlException(errors: details) }
    throw StumpError("Stump GraphQL response did not include data.")
  }
}
extension StumpGraphQlErrorDto {
  fileprivate func toDetail() throws -> StumpGraphQlErrorDetail? {
    guard let message = nonblank(message) else { return nil }
    return StumpGraphQlErrorDetail(
      message: message,
      path: try (path ?? []).map { try $0.content ?? $0.stumpWireJSON() },
      extensionCode: try extensions?["code"].flatMap {
        nonblank(try $0.content ?? $0.stumpWireJSON())
      })
  }
}
func stumpContainsIgnoringCase(_ value: String, _ part: String) -> Bool {
  let source = Array(value.utf16)
  let needle = Array(part.utf16)
  guard source.count >= needle.count else { return false }
  // Reuse Kotlin's simple case-insensitive comparison without Foundation canonical matching.
  return (0...(source.count - needle.count)).contains { start in
    caseInsensitiveCompare(
      String(decoding: source[start..<(start + needle.count)], as: UTF16.self), part) == 0
  }
}
public func isUnauthorizedGraphQlMessage(_ message: String) -> Bool {
  ["unauthorized", "not authenticated", "invalid token"].contains {
    stumpContainsIgnoringCase(message, $0)
  }
}
public func isUnauthorizedGraphQlExtensionCode(_ code: String) -> Bool {
  let normalized = trimmed(code).replacingOccurrences(of: "-", with: "_", options: .literal)
    .uppercased(with: Locale(identifier: "en_US_POSIX"))
  return [
    "UNAUTHENTICATED", "UNAUTHORIZED", "INVALID_TOKEN", "TOKEN_EXPIRED", "JWT_EXPIRED",
    "AUTHENTICATION_ERROR",
  ]
  .contains { textEquals($0, normalized) }
}
