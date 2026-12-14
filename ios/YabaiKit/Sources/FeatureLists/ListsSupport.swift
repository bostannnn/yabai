import CoreModel
import Foundation

/// Value pair for Kotlin Pair collections (Swift tuples cannot conform to Hashable).
public struct ListsPair<A: Hashable & Sendable, B: Hashable & Sendable>: Hashable, Sendable {
  public var first: A
  public var second: B
  public init(_ first: A, _ second: B) {
    self.first = first
    self.second = second
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    listsValueEquals(lhs.first, rhs.first) && listsValueEquals(lhs.second, rhs.second)
  }
  public func hash(into hasher: inout Hasher) {
    hashListsValue(first, into: &hasher)
    hashListsValue(second, into: &hasher)
  }
}
public enum ListsError: Error, Equatable, Sendable {
  case illegalState(String)
  case illegalArgument(String)
}
/// Lists uses Java's simple case comparison. Fold once per field, without normalization
/// or multi-character expansions. Searching the resulting string is literal.
struct ListsSearchNeedle {
  private let folded: String
  private let original: String?

  init(_ value: String) {
    folded = Self.fold(value)
    // Keep the original UTF-16 window semantics for a replacement character at a split surrogate.
    original = value.utf16.contains(0xFFFD) ? value : nil
  }

  func matches(_ text: String) -> Bool {
    if let original { return containsIgnoringCase(text, original) }
    return (Self.fold(text) as NSString).range(of: folded, options: .literal).location != NSNotFound
  }

  private static func fold(_ text: String) -> String {
    if text.canBeConverted(to: .ascii) { return text.lowercased() }
    var result = String.UnicodeScalarView()
    for scalar in text.unicodeScalars {
      result.append(UnicodeScalar(simpleCaseFold(scalar.value)) ?? scalar)
    }
    return String(result)
  }
}

func containsIgnoringCase(_ text: String, _ part: String) -> Bool {
  let a = Array(text.utf16)
  let b = Array(part.utf16)
  guard b.count <= a.count else { return false }
  return (0...(a.count - b.count)).contains { index in
    caseInsensitiveCompare(String(decoding: a[index..<(index + b.count)], as: UTF16.self), part)
      == 0
  }
}
func firstCharCase(_ text: String, upper: Bool) -> String {
  guard let unit = text.utf16.first, let scalar = UnicodeScalar(unit) else { return text }
  let mapped = upper ? rootUpper(String(scalar)) : rootLower(String(scalar))
  return (mapped.utf16.count == 1 ? mapped : String(scalar))
    + String(decoding: text.utf16.dropFirst(), as: UTF16.self)
}
func takeLists<T>(_ values: [T], _ count: Int) throws -> [T] {
  guard count >= 0 else {
    throw ListsError.illegalArgument("Requested element count \(count) is less than zero.")
  }
  return Array(values.prefix(count))
}

// Kotlin Pair and sealed data-class payloads retain literal string equality.
func listsValueEquals<T: Hashable>(_ lhs: T, _ rhs: T) -> Bool {
  if let a = lhs as? String, let b = rhs as? String { return textEquals(a, b) }
  if let a = lhs as? [String], let b = rhs as? [String] { return a.map(textKey) == b.map(textKey) }
  return lhs == rhs
}
func hashListsValue<T: Hashable>(_ value: T, into hasher: inout Hasher) {
  if let text = value as? String {
    hasher.combine(textKey(text))
  } else if let texts = value as? [String] {
    hasher.combine(texts.map(textKey))
  } else {
    hasher.combine(value)
  }
}
