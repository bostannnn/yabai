import Foundation

/// Value-copy convenience corresponding to Kotlin data-class copy, including explicit nil values.
public protocol ModelCopying {}
extension ModelCopying {
  public func copy(_ update: (inout Self) -> Void) -> Self {
    var result = self
    update(&result)
    return result
  }
}

public func currentEpochMillis() -> Int64 { Int64(floor(Date().timeIntervalSince1970 * 1000)) }

// Kotlin compares UTF-16 code units, not Swift's canonically equivalent grapheme clusters.
public func textKey(_ text: String) -> [UInt16] { Array(text.utf16) }
public func textEquals(_ a: String, _ b: String) -> Bool { a.utf16.elementsEqual(b.utf16) }
public func textLess(_ a: String, _ b: String) -> Bool { a.utf16.lexicographicallyPrecedes(b.utf16) }
public func rootLower(_ text: String) -> String {
  text.lowercased(with: Locale(identifier: "en_US_POSIX"))
}
public func rootUpper(_ text: String) -> String {
  text.uppercased(with: Locale(identifier: "en_US_POSIX"))
}
func kotlinWhitespace(_ unit: UInt16) -> Bool {
  // Character.isWhitespace || Character.isSpaceChar (Kotlin Char.isWhitespace).
  (9...13).contains(unit) || (28...32).contains(unit) || unit == 0xA0 || unit == 0x1680
    || (0x2000...0x200A).contains(unit) || unit == 0x2028 || unit == 0x2029 || unit == 0x202F
    || unit == 0x205F || unit == 0x3000
}
public func trimmed(_ text: String) -> String {
  if let first = text.utf16.first, let last = text.utf16.last,
    !kotlinWhitespace(first), !kotlinWhitespace(last) { return text }
  let units = Array(text.utf16)
  let start = units.firstIndex(where: { !kotlinWhitespace($0) }) ?? units.count
  let end = units.lastIndex(where: { !kotlinWhitespace($0) }).map { $0 + 1 } ?? start
  return String(decoding: units[start..<end], as: UTF16.self)
}
public func nonblank(_ text: String?) -> String? {
  text.flatMap { $0.utf16.allSatisfy(kotlinWhitespace) ? nil : $0 }
}
func nonempty(_ text: String?) -> String? { text.flatMap { $0.isEmpty ? nil : $0 } }
public func regexGroups(_ pattern: String, _ text: String) -> [String]? {
  regexGroups(try? NSRegularExpression(pattern: pattern), text)
}
func regexGroups(_ regex: NSRegularExpression?, _ text: String) -> [String]? {
  guard let regex, let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: text.utf16.count)),
    match.range == NSRange(location: 0, length: text.utf16.count)
  else { return nil }
  let ns = text as NSString
  return (0..<match.numberOfRanges).map {
    match.range(at: $0).location == NSNotFound ? "" : ns.substring(with: match.range(at: $0))
  }
}
package func words(_ text: String) -> [String] {
  // Java Regex \\s is ASCII unless UNICODE_CHARACTER_CLASS is explicitly requested.
  text.components(separatedBy: CharacterSet(charactersIn: " \t\n\u{000B}\u{000C}\r")).filter {
    !trimmed($0).isEmpty
  }
}
/// Case and accents don't count: "cafe" finds "Café", "pokemon" finds "Pokémon", "елка" finds "Ёлка".
package func normalizedSearchText(_ text: String) -> String { searchFold(trimmed(text)) }
package func searchFold(_ text: String) -> String {
  // ASCII has nothing to take apart, and its lowercase mapping has no contextual forms.
  if text.utf8.allSatisfy({ $0 < 128 }) { return text.lowercased() }
  let value = rootLower(text.decomposedStringWithCompatibilityMapping)
  guard value.unicodeScalars.contains(where: isAccent) else { return value }
  return String(String.UnicodeScalarView(value.unicodeScalars.lazy.filter { !isAccent($0) }))
}
/// Java's \p{M}. Latin, Greek and Cyrillic letters are told apart by their number, which is much faster.
private func isAccent(_ scalar: Unicode.Scalar) -> Bool {
  if scalar.value < 0x300 || (0x370..<0x483).contains(scalar.value) { return false }
  switch scalar.properties.generalCategory {
  case .nonspacingMark, .spacingMark, .enclosingMark: return true
  default: return false
  }
}
package func literalContains(_ text: String, _ part: String) -> Bool {
  (text as NSString).range(of: part, options: .literal).location != NSNotFound
}
public func literalPrefix(_ text: String, _ prefix: String) -> Bool {
  text.utf8.starts(with: prefix.utf8)
}
public func distinctBy<T, K: Hashable>(_ values: [T], _ key: (T) -> K) -> [T] {
  var seen = Set<K>()
  return values.filter { seen.insert(key($0)).inserted }
}
public func distinctText(_ values: [String]) -> [String] { distinctBy(values, textKey) }
func distinctTextOrder(_ values: [String]) -> [String] {
  distinctBy(values) { textKey(rootLower($0)) }.sorted { caseInsensitiveCompare($0, $1) < 0 }
}
// Java CASE_INSENSITIVE_ORDER uses simple upper-then-lower mapping, without expanding ß to ss.
package func simpleCaseFold(_ unit: UInt32) -> UInt32 {
  if unit < 0x80 { return (0x41...0x5A).contains(unit) ? unit + 0x20 : unit }
  if unit == 0x130 || unit == 0x131 { return 0x69 }
  guard let scalar = UnicodeScalar(unit) else { return unit }
  let up = Array(rootUpper(String(scalar)).unicodeScalars)
  let title = Array(
    String(scalar).capitalized(with: Locale(identifier: "en_US_POSIX")).unicodeScalars)
  let upper = up.count == 1 ? up[0] : title.count == 1 ? title[0] : scalar
  let down = Array(rootLower(String(upper)).unicodeScalars)
  return down.count == 1 ? down[0].value : upper.value
}
public func caseInsensitiveCompare(_ a: String, _ b: String) -> Int {
  var right = b.unicodeScalars.makeIterator()
  for lhs in a.unicodeScalars {
    guard let rhs = right.next() else { return 1 }
    if lhs == rhs { continue }
    let x = simpleCaseFold(lhs.value)
    let y = simpleCaseFold(rhs.value)
    if x != y { return x < y ? -1 : 1 }
  }
  return right.next() == nil ? 0 : -1
}
public func clamped<T: Comparable>(_ value: T, _ low: T, _ high: T) -> T {
  if value < low { return low }
  if value > high { return high }
  return value
}
public func kotlinInt(_ value: Double) -> Int {
  if value.isNaN { return 0 }
  if value >= Double(Int32.max) { return Int(Int32.max) }
  if value <= Double(Int32.min) { return Int(Int32.min) }
  return Int(value)
}
// Kotlin data classes use Double.compare: NaNs are equal and signed zeros differ.
func doubleValueKey(_ value: Double) -> UInt64 {
  value.isNaN ? Double.nan.bitPattern : value.bitPattern
}

/// Kotlin toIntOrNull accepts BMP decimal digits and enforces the signed 32-bit range.
public func kotlinIntOrNull(_ text: String) -> Int? {
  let units = Array(text.utf16)
  guard !units.isEmpty else { return nil }
  let sign: Int64 = units[0] == 45 ? -1 : 1
  let start = units[0] == 45 || units[0] == 43 ? 1 : 0
  guard start < units.count else { return nil }
  var result: Int64 = 0
  for unit in units.dropFirst(start) {
    guard let scalar = UnicodeScalar(unit), scalar.properties.numericType == .decimal,
      let digit = scalar.properties.numericValue
    else { return nil }
    result = result * 10 + Int64(digit)
    if result > (sign < 0 ? 2_147_483_648 : 2_147_483_647) { return nil }
  }
  return Int(result * sign)
}

/// java.lang.String.hashCode, over UTF-16 code units with 32-bit wrapping arithmetic.
public func kotlinStringHashCode(_ value: String) -> Int32 {
  value.utf16.reduce(Int32(0)) { ($0 &* 31) &+ Int32($1) }
}
