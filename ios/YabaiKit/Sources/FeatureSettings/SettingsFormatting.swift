import CoreModel
import Foundation

public func formatSettingsMoment(
  _ epochMillis: Int64, _ nowEpochMillis: Int64 = CoreModel.currentEpochMillis(),
  zone: TimeZone = .current
) -> String {
  let (sameYear, dayDifference, time) = momentParts(epochMillis, nowEpochMillis, zone)
  if sameYear && dayDifference == 0 { return "today at \(time)" }
  if sameYear && dayDifference == 1 { return "yesterday at \(time)" }
  let day = shortDayLabel(epochMillis, nowEpochMillis, zone)
  return sameYear ? "\(day) at \(time)" : day
}

public func formatSettingsShortMoment(
  _ epochMillis: Int64, _ nowEpochMillis: Int64 = CoreModel.currentEpochMillis(),
  zone: TimeZone = .current
) -> String {
  let (sameYear, dayDifference, time) = momentParts(epochMillis, nowEpochMillis, zone)
  if sameYear && dayDifference == 0 { return time }
  if sameYear && dayDifference == 1 { return "yesterday" }
  return shortDayLabel(epochMillis, nowEpochMillis, zone)
}

private func momentParts(_ epochMillis: Int64, _ nowEpochMillis: Int64, _ zone: TimeZone) -> (
  Bool, Int, String
) {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = zone
  calendar.locale = Locale(identifier: "en_US_POSIX")
  let then = Date(timeIntervalSince1970: Double(epochMillis) / 1000)
  let now = Date(timeIntervalSince1970: Double(nowEpochMillis) / 1000)
  let sameYear = calendar.component(.year, from: then) == calendar.component(.year, from: now)
  let difference =
    (calendar.ordinality(of: .day, in: .year, for: now) ?? 0)
    - (calendar.ordinality(of: .day, in: .year, for: then) ?? 0)
  let formatter = DateFormatter()
  formatter.calendar = calendar
  formatter.locale = Locale(identifier: "en_US_POSIX")
  formatter.timeZone = zone
  formatter.dateFormat = "HH:mm"
  return (sameYear, difference, formatter.string(from: then))
}

internal func settingsHostLabel(_ baseUrl: String) -> String {
  let value = trimmed(baseUrl)
  let afterScheme =
    value.range(of: "://", options: .literal).map { String(value[$0.upperBound...]) } ?? value
  return String(
    decoding: afterScheme.utf16.reversed().drop(while: { $0 == 47 }).reversed(), as: UTF16.self)
}
