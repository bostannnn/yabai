// Port of ServerTimestamps.kt. Keep behavior aligned with Android.
import Foundation

/// Strict ISO calendar parsing; fractional milliseconds are truncated, never rounded.
public func toServerEpochMillisOrNull(_ value: String?) -> Int64? {
  guard let value,
    let g = regexGroups(
      #"^([+-]?[0-9]{4,10})-([0-9]{2})-([0-9]{2})[Tt]([0-9]{2}):([0-9]{2})(?::([0-9]{2})(?:\.([0-9]{0,9}))?)?([Zz]|[+-][0-9]{2}:[0-9]{2}(?::[0-9]{2})?)?$"#,
      trimmed(value)),
    let year = Int(g[1]), let month = Int(g[2]), let day = Int(g[3]), let hour = Int(g[4]),
    let minute = Int(g[5])
  else { return nil }
  var second = Int(g[6]) ?? 0
  let fraction = g[7]
  let zone = g[8]
  // Instant.parse accepts leap seconds and midnight 24:00 only in its UTC shape.
  let instantUTC = zone.uppercased() == "Z" && !g[6].isEmpty
  let nextDay =
    hour == 24 && minute == 0 && second == 0 && fraction.allSatisfy { $0 == "0" } && instantUTC
  if instantUTC && hour == 23 && minute == 59 && second == 60 { second = 59 }
  guard (1...12).contains(month), (1...31).contains(day), (0...23).contains(hour) || nextDay,
    (0...59).contains(minute), (0...59).contains(second)
  else { return nil }
  var offset = 0
  if !zone.isEmpty && zone.uppercased() != "Z" {
    let parts = zone.dropFirst().split(separator: ":").compactMap { Int($0) }
    guard parts.count >= 2, parts[0] <= 18, parts[1] < 60, parts.count < 3 || parts[2] < 60,
      parts[0] != 18 || (parts[1] == 0 && (parts.count < 3 || parts[2] == 0))
    else { return nil }
    offset =
      (parts[0] * 3600 + parts[1] * 60 + (parts.count > 2 ? parts[2] : 0))
      * (zone.first == "-" ? -1 : 1)
  }
  let digits = g[1].drop(while: { $0 == "+" || $0 == "-" })
  if g[1].hasPrefix("+") {
    guard digits.count > 4 else { return nil }
  } else if g[1].hasPrefix("-") {
    guard year != 0 else { return nil }
  } else if digits.count != 4 {
    return nil
  }
  let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
  let monthLengths = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
  guard day <= monthLengths[month - 1] else { return nil }
  // java.time is proleptic Gregorian, including year zero. Integer days avoid Calendar's era/
  // cutover differences and Date's loss of millisecond precision for distant server timestamps.
  func floorDiv(_ value: Int64, _ divisor: Int64) -> Int64 {
    let quotient = value / divisor
    return value % divisor < 0 ? quotient - 1 : quotient
  }
  let previousYear = Int64(year) - 1
  let leapDays =
    floorDiv(previousYear, 4) - floorDiv(previousYear, 100) + floorDiv(previousYear, 400)
  let leapDaysBefore1970: Int64 = 1969 / 4 - 1969 / 100 + 1969 / 400
  let days =
    (Int64(year) - 1970) * 365 + leapDays - leapDaysBefore1970
    + Int64(monthLengths.prefix(month - 1).reduce(0, +) + day - 1) + (nextDay ? 1 : 0)
  let seconds = days * 86_400 + Int64((nextDay ? 0 : hour) * 3600 + minute * 60 + second - offset)
  let fractionMillis = Int64((fraction + "000").prefix(3)) ?? 0
  let shifted = seconds < 0 && fractionMillis > 0
  let (base, overflow) = (seconds + (shifted ? 1 : 0)).multipliedReportingOverflow(by: 1000)
  let (result, addOverflow) = base.addingReportingOverflow(fractionMillis - (shifted ? 1000 : 0))
  return overflow || addOverflow ? nil : result
}
extension String {
  public func toServerEpochMillisOrNull() -> Int64? { CoreModel.toServerEpochMillisOrNull(self) }
}
extension Optional where Wrapped == String {
  public func toServerEpochMillisOrNull() -> Int64? { CoreModel.toServerEpochMillisOrNull(self) }
}
