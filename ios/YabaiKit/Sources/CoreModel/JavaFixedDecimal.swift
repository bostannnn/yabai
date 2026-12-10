import Foundation

/// Java Formatter's fixed decimal, rounded half up from the shortest decimal representation.
public func javaFixedDecimal(_ value: Double, digits: Int) -> String {
  if value.isNaN { return "NaN" }
  if value.isInfinite { return value.sign == .minus ? "-Infinity" : "Infinity" }
  let places = max(0, min(2, digits))
  let locale = Locale(identifier: "en_US_POSIX")
  guard var decimal = Decimal(string: String(abs(value)), locale: locale) else {
    return String(value)
  }
  var rounded = Decimal()
  NSDecimalRound(&rounded, &decimal, places, .plain)
  let text = NSDecimalNumber(decimal: rounded).stringValue
  let parts = text.split(separator: ".", omittingEmptySubsequences: false)
  let whole = parts.first.map(String.init) ?? "0"
  let fraction = parts.dropFirst().first.map(String.init) ?? ""
  return (value.sign == .minus ? "-" : "") + whole
    + (places == 0
      ? "" : "." + fraction + String(repeating: "0", count: max(0, places - fraction.count)))
}
