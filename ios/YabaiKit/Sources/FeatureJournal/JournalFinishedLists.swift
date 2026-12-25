import CoreModel
import Foundation

extension Array where Element == JournalFinishedList {
  func selectedList(_ id: String?) -> JournalFinishedList? {
    guard let id else { return nil }
    return first { textEquals($0.id, id) }
  }
}

public struct JournalFinishedList: Hashable, Sendable {
  public var id: String
  public var name: String
  public var startedAtEpochMillis: Int64
  public var finishedAtEpochMillis: Int64
  public var bookCount: Int
  public var seriesCount: Int
  public var readMillis: Int64
  public var books: [ReadableItem]
  public init(
    id: String, name: String, startedAtEpochMillis: Int64, finishedAtEpochMillis: Int64,
    bookCount: Int, seriesCount: Int, readMillis: Int64, books: [ReadableItem]
  ) {
    self.id = id
    self.name = name
    self.startedAtEpochMillis = startedAtEpochMillis
    self.finishedAtEpochMillis = finishedAtEpochMillis
    self.bookCount = bookCount
    self.seriesCount = seriesCount
    self.readMillis = readMillis
    self.books = books
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.id, b.id) && textEquals(a.name, b.name)
      && a.startedAtEpochMillis == b.startedAtEpochMillis
      && a.finishedAtEpochMillis == b.finishedAtEpochMillis && a.bookCount == b.bookCount
      && a.seriesCount == b.seriesCount && a.readMillis == b.readMillis && a.books == b.books
  }
  public func hash(into h: inout Hasher) {
    h.combine(textKey(id))
    h.combine(textKey(name))
    h.combine(startedAtEpochMillis)
    h.combine(finishedAtEpochMillis)
    h.combine(bookCount)
    h.combine(seriesCount)
    h.combine(readMillis)
    h.combine(books)
  }
  public func figuresLine() -> String {
    [
      bookCount == 1 ? "1 book" : "\(bookCount) books",
      seriesCount > 0 ? "\(seriesCount) series" : nil,
      readMillis > 0 ? "\(formatJournalReadingTime(readMillis)) read" : nil,
    ].compactMap { $0 }.joined(separator: " · ")
  }
  public func figures(zone: TimeZone = .current) -> [(String, String)] {
    [
      (String(bookCount), bookCount == 1 ? "book" : "books"), (String(seriesCount), "series"),
      (shortReadingTime(readMillis), "read"),
      (String(days(zone: zone)), days(zone: zone) == 1 ? "day" : "days"),
    ]
  }
  public func datesLine(_ nowEpochMillis: Int64, zone: TimeZone = .current) -> String {
    let c = calendarIn(zone)
    let started = c.startOfDay(for: journalDate(startedAtEpochMillis))
    let finished = c.startOfDay(for: journalDate(finishedAtEpochMillis))
    let today = c.startOfDay(for: journalDate(nowEpochMillis))
    let text =
      finished == today
      ? "finished today"
      : finished == c.date(byAdding: .day, value: -1, to: today)
        ? "finished yesterday"
        : "finished \(formatShortDate(finishedAtEpochMillis, timeZone: zone))"
    return started == finished
      ? "F" + text.dropFirst()
      : "Started \(formatShortDate(startedAtEpochMillis, timeZone: zone)) · \(text)"
  }
  public func days(zone: TimeZone = .current) -> Int64 {
    let c = calendarIn(zone)
    return Int64(
      max(
        0,
        c.dateComponents(
          [.day], from: c.startOfDay(for: journalDate(startedAtEpochMillis)),
          to: c.startOfDay(for: journalDate(finishedAtEpochMillis))
        ).day ?? 0)) + 1
  }
}
func shortReadingTime(_ millis: Int64) -> String {
  let minutes = millis / 60_000
  if minutes <= 0 { return "–" }
  if minutes < 60 { return "\(minutes) min" }
  return "\(minutes / 60) h \(String(format: "%02d", minutes % 60))"
}
func monthName(_ epochMillis: Int64, timeZone: TimeZone = .current) -> String {
  journalDateText(epochMillis, "MMMM", timeZone)
}
