import Foundation
import Darwin

/// Makes a server-provided URL absolute only when scheme, host and effective port match.
/// Uses Java URI's hierarchical resolution rules, retaining raw spelling and escapes.
/// Foundation URL would repair illegal spaces and normalize different paths, which is
/// unsuitable for this credential boundary. Opaque URIs have no host and cannot pass.
public func resolveSameOriginUrl(_ url: String, baseUrl: String) -> String? {
  // Kotlin trimEnd('/') applies to the complete raw string, even after ? or #.
  let baseText = String(decoding: baseUrl.utf8.reversed().drop(while: { $0 == 47 }).reversed(), as: UTF8.self) + "/"
  guard let base = JavaHierarchicalURI(baseText), base.scheme != nil, base.host != nil,
    let candidate = JavaHierarchicalURI(url)
  else { return nil }
  let resolved = candidate.scheme == nil ? base.resolving(candidate) : candidate
  // Both scheme and host have already been validated as ASCII. Their lowercase equality
  // therefore needs no Unicode normalization, locale, or CoreModel string helpers.
  guard let scheme = resolved.scheme, let host = resolved.host,
    scheme.lowercased() == base.scheme?.lowercased(),
    host.lowercased() == base.host?.lowercased(), resolved.effectivePort == base.effectivePort
  else { return nil }
  return resolved.text
}

private struct JavaHierarchicalURI {
  var scheme: String?
  var authority: String?
  var serializedAuthority: String?
  var originalText: String?
  var host: String?
  var port: Int32?
  var path: String
  var query: String?
  var fragment: String?

  init?(_ text: String) {
    originalText = text
    guard let parts = uriComponents(
      #"(?:([A-Za-z][A-Za-z0-9+.-]*):)?(?://([^/?#]*))?([^?#]*)(?:\?([^#]*))?(?:#(.*))?"#, text
    ), parts.count == 5 else { return nil }
    scheme = parts[0]
    authority = parts[1]
    path = parts[2] ?? ""
    query = parts[3]
    fragment = parts[4]
    guard validURIComponent(path, extraASCII: "/;:@&=+$,"),
      query.map({ validURIComponent($0, extraASCII: "/?;:@&=+$,[]") }) ?? true,
      fragment.map({ validURIComponent($0, extraASCII: "/?;:@&=+$,[]") }) ?? true
    else { return nil }
    if scheme != nil && path.utf8.first != 47 && authority == nil { return nil }
    if scheme == nil && authority == nil {
      let firstSegment = path.utf8.prefix(while: { $0 != 47 })
      guard !firstSegment.contains(58) else { return nil }
    }
    if authority?.isEmpty == true {
      guard !path.isEmpty || query != nil || fragment != nil else { return nil }
      authority = nil
    }
    if let authority {
      guard let server = parseServerAuthority(authority) else { return nil }
      host = server.host
      port = server.port
      serializedAuthority = (server.userInfo.map { $0 + "@" } ?? "") + server.host
        + (server.port.map { ":" + String($0) } ?? "")
    }
  }

  var effectivePort: Int32 {
    port ?? (scheme?.lowercased() == "https" ? 443 : scheme?.lowercased() == "http" ? 80 : -1)
  }

  var text: String {
    // URI.toString preserves a parsed URI verbatim, but a newly resolved URI rebuilds
    // server authority from host/port, dropping an empty port or its leading zeros.
    if let originalText { return originalText }
    return (scheme.map { $0 + ":" } ?? "") + (serializedAuthority.map { "//" + $0 } ?? "") + path
      + (query.map { "?" + $0 } ?? "") + (fragment.map { "#" + $0 } ?? "")
  }

  func resolving(_ child: Self) -> Self {
    if child.authority == nil, child.path.isEmpty, child.query == nil,
      let childFragment = child.fragment, let fragment,
      childFragment.utf8.elementsEqual(fragment.utf8) { return self }
    var result = child
    result.originalText = nil
    result.scheme = scheme
    if child.authority != nil { return result }
    result.authority = authority
    result.serializedAuthority = serializedAuthority
    result.host = host
    result.port = port
    if child.path.isEmpty && child.query == nil && child.fragment != nil {
      result.path = path
      result.query = query
    } else if child.path.utf8.first != 47 {
      let parent = path.utf8.lastIndex(of: 47).map { String(decoding: path.utf8[...$0], as: UTF8.self) } ?? ""
      result.path = normalizeJavaPath(parent + child.path)
    }
    return result
  }
}

/// Whole-input matching; captures retain the original UTF-16 spelling.
private func uriComponents(_ pattern: String, _ text: String) -> [String?]? {
  guard let regex = try? NSRegularExpression(pattern: pattern),
    let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: text.utf16.count)),
    match.range == NSRange(location: 0, length: text.utf16.count)
  else { return nil }
  let source = text as NSString
  return (1..<match.numberOfRanges).map {
    let range = match.range(at: $0)
    return range.location == NSNotFound ? nil : source.substring(with: range)
  }
}

private func validURIComponent(_ text: String, extraASCII: String) -> Bool {
  let extra = Array(("_-!.~*'()" + extraASCII).utf8)
  var escapedDigits = 0
  for scalar in text.unicodeScalars {
    let value = scalar.value
    if escapedDigits > 0 {
      guard (48...57).contains(value) || (65...70).contains(value) || (97...102).contains(value) else { return false }
      escapedDigits -= 1
    } else if value == 37 {
      escapedDigits = 2
    } else if value < 128 {
      guard (48...57).contains(value) || (65...90).contains(value) || (97...122).contains(value)
        || extra.contains(UInt8(value)) else { return false }
    } else if (128...159).contains(value) || CharacterSet.whitespacesAndNewlines.contains(scalar) {
      return false
    }
  }
  return escapedDigits == 0
}

private func parseServerAuthority(_ authority: String) -> (host: String, port: Int32?, userInfo: String?)? {
  // A Java registry-based authority has no host, and fails this module's origin check.
  guard let parts = uriComponents(#"(?:([^@]*)@)?(\[[^\]]+\]|[^:]*)(?::([0-9]*))?"#, authority),
    parts.count == 3, let host = parts[1], !host.isEmpty,
    parts[0].map({ validURIComponent($0, extraASCII: ";:&=+$,") }) ?? true
  else { return nil }
  if host.utf8.first == 91 {
    let addressAndZone = host.dropFirst().dropLast().split(separator: "%", maxSplits: 1, omittingEmptySubsequences: false)
    guard let address = addressAndZone.first else { return nil }
    var binary = in6_addr()
    guard String(address).withCString({ inet_pton(AF_INET6, $0, &binary) }) == 1 else { return nil }
    if addressAndZone.count > 1, let zone = addressAndZone.last {
      guard !zone.isEmpty, zone.utf8.allSatisfy({
        (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 95 || $0 == 46
      }) else { return nil }
    }
  } else {
    let labels = host.split(separator: ".", omittingEmptySubsequences: false)
    let nonTrailing = host.utf8.last == 46 ? Array(labels.dropLast()) : labels
    guard !nonTrailing.isEmpty, nonTrailing.allSatisfy({ label in
      guard let first = label.utf8.first, let last = label.utf8.last else { return false }
      return first != 45 && last != 45 && label.utf8.allSatisfy {
        (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || $0 == 45
      }
    }) else { return nil }
    if nonTrailing.count > 1, let last = nonTrailing.last?.utf8.first, (48...57).contains(last) {
      // Java requires an alphabetic top label unless the host is a dotted IPv4 address.
      guard labels.count == 4, labels.allSatisfy({ label in
        !label.isEmpty && label.utf8.allSatisfy { (48...57).contains($0) }
          && UInt8(label) != nil
      }) else { return nil }
    }
  }
  var port: Int32?
  if let rawPort = parts[2], !rawPort.isEmpty {
    guard let value = Int32(rawPort) else { return nil }
    port = value
  }
  return (host, port, parts[0])
}

private func normalizeJavaPath(_ path: String) -> String {
  let absolute = path.utf8.first == 47
  let segments = path.split(separator: "/", omittingEmptySubsequences: true)
  var result: [Substring] = []
  var trailingSlash = path.utf8.last == 47
  for (index, segment) in segments.enumerated() {
    if segment.utf8.elementsEqual([46]) {
      if index == segments.count - 1 { trailingSlash = true }
    } else if segment.utf8.elementsEqual([46, 46]), let previous = result.last,
      !previous.utf8.elementsEqual([46, 46]) {
      result.removeLast()
      if index == segments.count - 1 { trailingSlash = true }
    } else {
      result.append(segment)
    }
  }
  var normalized = (absolute ? "/" : "") + result.joined(separator: "/")
  if trailingSlash && !result.isEmpty { normalized += "/" }
  // Java protects a newly exposed ':' in the first relative segment from becoming a scheme.
  if !absolute, result.first?.utf8.contains(58) == true { normalized = "./" + normalized }
  return normalized
}
