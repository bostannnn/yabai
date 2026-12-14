import CoreModel
import Foundation

public let SERVER_URL_SCHEME_MESSAGE = "Enter a server URL that starts with http:// or https://."
public let HTTP_WARNING_MESSAGE = "HTTP is not encrypted. Use HTTPS when possible."
public enum ServerBaseUrlValidation: Hashable, Sendable {
  case valid(normalizedBaseUrl: String, cleartextWarningMessage: String?)
  case invalid(message: String)
  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case let (.valid(a, aw), .valid(b, bw)): return textEquals(a, b) && aw.map(textKey) == bw.map(textKey)
    case let (.invalid(a), .invalid(b)): return textEquals(a, b)
    default: return false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case let .valid(url, warning): hasher.combine(0); hasher.combine(textKey(url)); hasher.combine(warning.map(textKey))
    case let .invalid(message): hasher.combine(1); hasher.combine(textKey(message))
    }
  }
  fileprivate func normalizedBaseUrlOrNull() -> String? {
    if case .valid(let url, _) = self { return url }
    return nil
  }
}
public func normalizeServerBaseUrl(baseUrl: String) -> String? {
  validateServerBaseUrl(baseUrl: baseUrl).normalizedBaseUrlOrNull()
}
public func validateServerBaseUrl(baseUrl: String) -> ServerBaseUrlValidation {
  let value = String(trimmed(baseUrl).reversed().drop(while: { $0 == "/" }).reversed())
  let lower = value.lowercased(with: Locale(identifier: "en_US"))
  guard !trimmed(value).isEmpty,
        lower.hasPrefix("http://") || lower.hasPrefix("https://"),
        let uri = RemoteURI(value), nonblank(uri.host) != nil else {
    return .invalid(message: SERVER_URL_SCHEME_MESSAGE)
  }
  return .valid(normalizedBaseUrl: value,
                cleartextWarningMessage: lower.hasPrefix("http://") ? HTTP_WARNING_MESSAGE : nil)
}

/// The java.net.URI subset used here: strict input, decoded components, then the seven-argument
/// constructor's quoting. In particular decoded %2F and %26 become structural '/' and '&'.
public struct RemoteURI {
  public internal(set) var scheme: String?
  var userInfo: String?
  var host: String?
  var port: Int?
  var path: String
  var query: String?
  public var fragment: String?
  public init?(_ value: String) {
    guard !value.unicodeScalars.contains(where: {
      $0.value <= 32 || $0.value == 127 || "<>\"{}|\\^`".unicodeScalars.contains($0)
    }) else { return nil }
    let bytes = Array(value.utf8)
    for (index, byte) in bytes.enumerated() where byte == 37 {
      guard index + 2 < bytes.count,
            bytes[(index + 1)...(index + 2)].allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }) else { return nil }
    }
    guard let components = URLComponents(string: value) else { return nil }
    // Foundation repairs raw brackets; only a bracketed IPv6 host may contain them here.
    var outsideHost = value
    if let h = components.host, h.hasPrefix("["),
       let start = value.range(of: "//", options: .literal)?.upperBound {
      let end = value[start...].firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" }) ?? value.endIndex
      let hostStart = value[start..<end].lastIndex(of: "@").map { value.index(after: $0) } ?? start
      if let range = value.range(of: h, options: [.literal, .anchored], range: hostStart..<end) {
        outsideHost.removeSubrange(range)
      }
    }
    guard !outsideHost.utf8.contains(91), !outsideHost.utf8.contains(93) else { return nil }
    scheme = components.scheme
    userInfo = components.user.map { $0 + (components.password.map { ":" + $0 } ?? "") }
    host = components.host
    port = components.port
    path = components.path
    query = components.query
    fragment = components.fragment
    // Java parses an invalid DNS authority as a registry authority, whose getHost() is null.
    if let h = host, !h.hasPrefix("[") {
      let labels = h.split(separator: ".", omittingEmptySubsequences: false)
      var valid = !h.isEmpty && labels.enumerated().allSatisfy { index, label in
        if label.isEmpty { return index == labels.count - 1 }
        return label.first != "-" && label.last != "-" && label.utf8.allSatisfy {
          (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45
        }
      }
      if labels.count == 4 && labels.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }) {
        valid = valid && labels.allSatisfy { Int($0).map { (0...255).contains($0) } == true }
      } else {
        let dnsLabels = labels.last?.isEmpty == true ? labels.dropLast() : labels[...]
        if dnsLabels.count > 1, let first = dnsLabels.last?.utf8.first {
          valid = valid && ((65...90).contains(first) || (97...122).contains(first))
        }
      }
      if !valid { host = nil }
    }
  }
  var origin: String? {
    guard let scheme, let host else { return nil }
    let lower = rootLower(scheme)
    return "\(lower)://\(rootLower(host)):\(port ?? (lower == "https" ? 443 : lower == "http" ? 80 : -1))"
  }
  public func rendered() -> String? {
    // Opaque URIs have null paths in Java and cannot be rebuilt by this constructor.
    if scheme != nil && host == nil && !path.hasPrefix("/") { return nil }
    var result = scheme.map { $0 + ":" } ?? ""
    if let host {
      result += "//"
      if let userInfo { result += quote(userInfo, allowed: ";:&=+$,") + "@" }
      result += host
      if let port { result += ":\(port)" }
    }
    result += quote(path, allowed: ";/:@&=+$,")
    if let query { result += "?" + quote(query, allowed: ";/?:@&=+$,[]") }
    if let fragment { result += "#" + quote(fragment, allowed: ";/?:@&=+$,[]") }
    return result
  }
  private func quote(_ value: String, allowed: String) -> String {
    let characters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-!.~*'()" + allowed)
    return value.unicodeScalars.map { scalar in
      if scalar.value >= 128 || characters.contains(scalar) { return String(scalar) }
      return scalar.utf8.map { String(format: "%%%02X", $0) }.joined()
    }.joined()
  }
}
