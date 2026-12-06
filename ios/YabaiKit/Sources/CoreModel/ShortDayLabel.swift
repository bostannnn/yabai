// Port of ShortDayLabel.kt. Keep behavior aligned with Android.
import Foundation

/// Date-only inputs are read in the explicit calendar zone (UTC by default).
public func shortDayLabel(day: Date, today: Date, zone: TimeZone = .gmt) -> String {
  guard let date = gregorianDay(day, zone: zone),
    let current = gregorianDay(today, zone: zone)
  else { return "" }
  let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  let label = "\(date.day) \(months[date.month - 1])"
  if date.year == current.year { return label }
  // DateTimeFormatter yyyy is year-of-era, padded to four digits, with '+' above 9999.
  let yearOfEra = date.year > 0 ? date.year : 1 - date.year
  let digits = String(yearOfEra)
  let year =
    yearOfEra > 9999
    ? "+" + digits : String(repeating: "0", count: max(0, 4 - digits.count)) + digits
  return label + " " + year
}

// java.time.LocalDate is proleptic Gregorian. Foundation's Gregorian calendar has a 1582
// cutover. Split epoch days into 400-year eras, with March as month zero, to avoid it.
private func gregorianDay(_ date: Date, zone: TimeZone) -> (year: Int, month: Int, day: Int)? {
  guard date.timeIntervalSince1970.isFinite else { return nil }
  let localSeconds = date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: date))
  // Leave arithmetic headroom even for Date values outside Kotlin's representable date range.
  guard let epochDay = Int(exactly: floor(localSeconds / 86_400)),
    epochDay > Int.min / 2, epochDay < Int.max / 2
  else { return nil }
  let shifted = epochDay + 719_468
  let era = (shifted >= 0 ? shifted : shifted - 146_096) / 146_097
  let dayOfEra = shifted - era * 146_097
  let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
  let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
  let marchMonth = (5 * dayOfYear + 2) / 153
  let day = dayOfYear - (153 * marchMonth + 2) / 5 + 1
  let month = marchMonth + (marchMonth < 10 ? 3 : -9)
  return (yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month, day)
}

public func shortDayLabel(
  _ epochMillis: Int64, _ nowEpochMillis: Int64 = currentEpochMillis(), _ zone: TimeZone = .current
) -> String {
  shortDayLabel(
    day: Date(timeIntervalSince1970: Double(epochMillis) / 1000),
    today: Date(timeIntervalSince1970: Double(nowEpochMillis) / 1000), zone: zone)
}
