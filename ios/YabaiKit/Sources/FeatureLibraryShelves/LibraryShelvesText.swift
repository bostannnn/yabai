import CoreModel
import FeatureLibrary
import Foundation

internal func continueReadingSupportingText(_ item: ReadableItem) -> String {
  item.librarySecondaryText() ?? item.title
}
extension ContinueReadingShelfItem {
  internal func tileSupportingText() -> String { continueReadingSupportingText(item) }
  internal func tileMetaText() throws -> String { try progress.tileLabel ?? "" }
}
extension NextInSeriesShelfItem {
  internal func tileSupportingText() -> String { item.librarySecondaryText() ?? item.title }
  internal func tileMetaText() -> String {
    // A book's secondary text names its author. Only comics have an issue subtitle.
    let issue = currentItem.kind == .COMIC ? currentItem.librarySecondaryText() : nil
    return "After \(issue ?? currentItem.title)"
  }
}
extension RecentlyFinishedShelfItem {
  internal func tileSupportingText() -> String { item.librarySecondaryText() ?? progress.label }
  internal func tileMetaText(
    nowEpochMillis: Int64, zone: TimeZone = .current, locale: Locale = .current
  ) -> String {
    let finishedAt = progress.lastReadAtEpochMillis
    guard finishedAt > 0 else { return "Finished" }
    if nowEpochMillis &- finishedAt < 604_800_000 {
      return shelfRelativeTime(finishedAt, nowEpochMillis, locale: locale)
    }
    return shortDayLabel(finishedAt, nowEpochMillis, zone)
  }
}
// DateUtils uses the system zone for relative days; the Kotlin zone parameter only affects the date branch.
private func shelfRelativeTime(_ time: Int64, _ now: Int64, locale: Locale) -> String {
  let duration = (now &- time).magnitude
  let past = now >= time
  let formatter = RelativeDateTimeFormatter()
  formatter.locale = locale
  formatter.unitsStyle = .short  // FORMAT_ABBREV_RELATIVE is ICU's SHORT style
  formatter.formattingContext = .beginningOfSentence
  var components = DateComponents()
  let sign = past ? -1 : 1
  if duration < 3_600_000 {
    components.minute = sign * Int(duration / 60_000)
    formatter.dateTimeStyle = .numeric
  } else if duration < 86_400_000 {
    components.hour = sign * Int(duration / 3_600_000)
    formatter.dateTimeStyle = .numeric
  } else if duration < 604_800_000 {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    let day = calendar.startOfDay(for: Date(timeIntervalSince1970: Double(time) / 1000))
    let today = calendar.startOfDay(for: Date(timeIntervalSince1970: Double(now) / 1000))
    components.day = calendar.dateComponents([.day], from: today, to: day).day ?? 0
    formatter.dateTimeStyle = .named
  } else {
    // Future dates also enter DateUtils because the outer comparison is signed.
    let date = Date(timeIntervalSince1970: Double(time) / 1000)
    let current = Date(timeIntervalSince1970: Double(now) / 1000)
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    let dateFormatter = DateFormatter()
    dateFormatter.locale = locale
    dateFormatter.timeZone = .current
    dateFormatter.calendar = calendar
    dateFormatter.setLocalizedDateFormatFromTemplate(
      calendar.component(.year, from: date) == calendar.component(.year, from: current)
        ? "MMMMd" : "yMMMMd")
    return dateFormatter.string(from: date)
  }
  // Foundation drops the direction at an integer zero. Android retains LAST for now >= time.
  // Short minute forms use the same unit for every count in the realistic locales (CLDR), so the
  // past form of 2 with its number swapped for 0 is the past form of 0.
  if duration < 60_000 && past {
    let numbers = NumberFormatter()
    numbers.locale = locale
    numbers.numberStyle = .decimal
    let two = numbers.string(from: 2) ?? "2"
    let zero = numbers.string(from: 0) ?? "0"
    return formatter.localizedString(from: DateComponents(minute: -2))
      .replacingOccurrences(of: two, with: zero, options: .literal)
  }
  return formatter.localizedString(from: components)
}
