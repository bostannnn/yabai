// Domain types and entity mappers remain in their original owners; no duplicate model layer.
@_exported import CoreModel
import Foundation

func calendarIn(_ timeZone: TimeZone) -> Calendar {
  var calendar = journalCalendar()
  calendar.timeZone = timeZone
  calendar.firstWeekday = 1
  calendar.minimumDaysInFirstWeek = 1
  return calendar
}
func journalDate(_ millis: Int64) -> Date { Date(timeIntervalSince1970: Double(millis) / 1000) }
func journalMillis(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
func journalDateText(_ millis: Int64, _ pattern: String, _ zone: TimeZone) -> String {
  let formatter = DateFormatter()
  formatter.calendar = calendarIn(zone)
  formatter.locale = Locale(identifier: "en_US_POSIX")
  formatter.timeZone = zone
  formatter.dateFormat = pattern
  formatter.amSymbol = "AM"
  formatter.pmSymbol = "PM"
  return formatter.string(from: journalDate(millis))
}
