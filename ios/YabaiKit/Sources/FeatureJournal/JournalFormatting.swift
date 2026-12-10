import CoreModel
import Foundation

extension JournalReadingEventType {
  public var label: String {
    switch self {
    case .STARTED: "Started"
    case .CONTINUED: "Continued"
    case .FINISHED: "Finished"
    }
  }
}
extension JournalReadingEvent {
  public func progressLabel(timeZone: TimeZone = .current) -> String {
    if let toPage, let pageCount {
      return fromPage.map { "\($0) -> \(toPage) / \(pageCount)" } ?? "\(toPage) / \(pageCount)"
    }
    if let toPercent {
      let to = kotlinInt(toPercent * 100)
      return fromPercent.map { "\(kotlinInt($0 * 100))% -> \(to)%" } ?? "\(to)%"
    }
    return formatDateTime(occurredAtEpochMillis, timeZone: timeZone)
  }
}
extension Int {
  public func stars() -> String {
    String(repeating: "*", count: clamped(self, 1, 10))
      + String(repeating: "·", count: 10 - clamped(self, 1, 10))
  }
}
extension SourceType { public func displayName() -> String { rawValue.displayName() } }
extension String {
  public func displayName() -> String {
    let units = Array(rootLower(self).utf16)
    guard let first = units.first else { return "" }
    return rootUpper(String(decoding: [first], as: UTF16.self))
      + String(decoding: units.dropFirst(), as: UTF16.self)
  }
}
public func formatShortDate(_ epochMillis: Int64, timeZone: TimeZone = .current) -> String {
  journalDateText(epochMillis, "d MMM", timeZone)
}
public func formatDateTime(_ epochMillis: Int64, timeZone: TimeZone = .current) -> String {
  journalDateText(epochMillis, "MMM d, h:mm a", timeZone)
}
func localDateKey(_ epochMillis: Int64, timeZone: TimeZone = .current) -> Int {
  let c = calendarIn(timeZone)
  let date = journalDate(epochMillis)
  return c.component(.year, from: date) * 1000 + (c.ordinality(of: .day, in: .year, for: date) ?? 1)
}
