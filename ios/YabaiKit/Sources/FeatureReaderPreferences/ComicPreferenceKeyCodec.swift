import Foundation

internal func encodeComicPreferenceId(_ value: String) -> String {
  Data(value.utf8).base64EncodedString()
    .replacingOccurrences(of: "+", with: "-", options: .literal)
    .replacingOccurrences(of: "/", with: "_", options: .literal)
    .replacingOccurrences(of: "=", with: "", options: .literal)
}

/// Java's URL decoder accepts unpadded input, but any explicit padding must be complete.
internal func decodeComicPreferenceId(_ value: String) -> String? {
  let bytes = Array(value.utf8)
  let contentCount = bytes.firstIndex(of: 61) ?? bytes.count
  guard
    bytes.prefix(contentCount).allSatisfy({
      (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45
        || $0 == 95
    })
  else { return nil }
  let remainder = contentCount % 4
  guard remainder != 1 else { return nil }
  let requiredPadding = (4 - remainder) % 4
  if contentCount < bytes.count {
    guard requiredPadding > 0, bytes.count - contentCount == requiredPadding,
      bytes.suffix(requiredPadding).allSatisfy({ $0 == 61 })
    else { return nil }
  }
  let base = String(decoding: bytes.prefix(contentCount), as: UTF8.self)
    .replacingOccurrences(of: "-", with: "+", options: .literal)
    .replacingOccurrences(of: "_", with: "/", options: .literal)
  guard let data = Data(base64Encoded: base + String(repeating: "=", count: requiredPadding)) else {
    return nil
  }
  return decodeJavaUTF8(data)
}

/// Java groups a UTF-8 encoded surrogate (or its truncated two-byte prefix) into one
/// replacement character. Swift otherwise repairs each of those bytes separately.
private func decodeJavaUTF8(_ data: Data) -> String {
  let bytes = Array(data)
  var repaired: [UInt8] = []
  var index = 0
  while index < bytes.count {
    if bytes[index] == 0xED, index + 1 < bytes.count,
      (0xA0...0xBF).contains(bytes[index + 1])
    {
      repaired.append(contentsOf: [0xEF, 0xBF, 0xBD])
      index += 2
      if index < bytes.count, (0x80...0xBF).contains(bytes[index]) { index += 1 }
    } else {
      repaired.append(bytes[index])
      index += 1
    }
  }
  return String(decoding: repaired, as: UTF8.self)
}
