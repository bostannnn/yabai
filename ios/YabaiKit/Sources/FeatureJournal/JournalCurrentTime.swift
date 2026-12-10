import Foundation

public let MinClockRefreshDelayMillis: Int64 = 1_000
public func millisUntilNextLocalDay(_ epochMillis: Int64, timeZone: TimeZone = .current) -> Int64 {
  let c = calendarIn(timeZone)
  let date = journalDate(epochMillis)
  guard let next = c.date(byAdding: .day, value: 1, to: date) else { return 0 }
  return journalMillis(c.startOfDay(for: next)) - epochMillis
}
