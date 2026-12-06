// Port of ShortDayLabel.kt. Keep behavior aligned with Android.
import Foundation

/// Date-only inputs are read in the explicit calendar zone (UTC by default).
public func shortDayLabel(day: Date, today: Date, zone: TimeZone = .gmt) -> String {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = zone
  calendar.locale = Locale(identifier: "en_US")
  let format = DateFormatter()
  format.calendar = calendar
  format.timeZone = zone
  format.locale = Locale(identifier: "en_US")
  format.dateFormat =
    calendar.component(.year, from: day) == calendar.component(.year, from: today)
    ? "d MMM" : "d MMM yyyy"
  return format.string(from: day)
}
public func shortDayLabel(
  _ epochMillis: Int64, _ nowEpochMillis: Int64 = currentEpochMillis(), _ zone: TimeZone = .current
) -> String {
  shortDayLabel(
    day: Date(timeIntervalSince1970: Double(epochMillis) / 1000),
    today: Date(timeIntervalSince1970: Double(nowEpochMillis) / 1000), zone: zone)
}
