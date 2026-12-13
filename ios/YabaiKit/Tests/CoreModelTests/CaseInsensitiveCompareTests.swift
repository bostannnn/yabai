import CoreModel
import Foundation
import Testing

struct CaseInsensitiveCompareTests {
  @Test func matchesOriginalComparisonInBothOrders() {
    let titles = [
      "", "A", "a", "Z", "z", "[Archive]", "The Winter Archive", "the winter archive",
      "The Winter Archive 2", "The Winter Archive 10", "The Winter Archive #2!",
      "Café de Flore", "CAFÉ DE FLORE", "Cafe\u{301} de Flore", "Émile", "émile",
      "Война и мир", "ВОЙНА И МИР", "ΟΔΥΣΣΕΥΣ", "Οδυσσεύς", "Σ", "σ", "ς",
      "Straße", "STRAẞE", "STRASSE", "İstanbul", "Istanbul", "ıstanbul", "istanbul",
    ]
    for left in titles {
      for right in titles {
        #expect(caseInsensitiveCompare(left, right) == originalCompare(left, right))
      }
    }
  }
}

// Keep the pre-optimization fold independent of the production ASCII fast path.
private func originalFold(_ unit: UInt32) -> UInt32 {
  if unit == 0x130 || unit == 0x131 { return 0x69 }
  guard let scalar = UnicodeScalar(unit) else { return unit }
  let up = Array(rootUpper(String(scalar)).unicodeScalars)
  let title = Array(
    String(scalar).capitalized(with: Locale(identifier: "en_US_POSIX")).unicodeScalars)
  let upper = up.count == 1 ? up[0] : title.count == 1 ? title[0] : scalar
  let down = Array(rootLower(String(upper)).unicodeScalars)
  return down.count == 1 ? down[0].value : upper.value
}

private func originalCompare(_ a: String, _ b: String) -> Int {
  let left = a.unicodeScalars.map { originalFold($0.value) }
  let right = b.unicodeScalars.map { originalFold($0.value) }
  if left == right { return 0 }
  return left.lexicographicallyPrecedes(right) ? -1 : 1
}
