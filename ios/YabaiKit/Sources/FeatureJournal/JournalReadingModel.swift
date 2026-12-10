import CoreModel
import Foundation

public struct JournalReadItem: Hashable, Sendable {
  public let summary: JournalItemSummary
  public let readingMillis: Int64
  public let readingDays: Int
  public let pages: Int
  public let finishedAtEpochMillis: Int64?
  public var needsRating: Bool { finishedAtEpochMillis != nil && summary.entry?.rating == nil }
}
public struct JournalWhatYouRead: Hashable, Sendable {
  public let read: [JournalReadItem]
  public let opened: [JournalReadItem]
}
public struct JournalSummary: Hashable, Sendable {
  public var readingMillis: Int64
  public var readingDays: Int
  public var daysSoFar: Int
  public var isCurrent: Bool
  public var currentRun: JournalReadingRun?
  public var longestRun: JournalReadingRun?
  public var finished: Int
  public var waitingForRating: Int
  public var soleFinishedTitle: String?
  public var bookMillis: Int64
  public var comicMillis: Int64
  public var pages: Int
  public var bookPages: Int
  public var comicPages: Int
  public var booksLoading: Bool = false
  public var millisPerReadingDay: Int64? {
    readingMillis > 0 && readingDays > 0 ? readingMillis / Int64(readingDays) : nil
  }
  public func daysLine(_ period: JournalPeriod, timeZone: TimeZone = .current) -> String {
    if let run = currentRun, period == .MONTH {
      return run.first.dayOfMonth == 1
        ? "Every day this month"
        : "Every day since \(formatShortDate(run.first.startEpochMillis(timeZone: timeZone), timeZone: timeZone))"
    }
    if let run = longestRun { return "Longest run \(run.length) days, \(run.rangeLabel())" }
    return isCurrent
      ? "Of \(daysSoFar) so far\(period == .YEAR ? " this year" : "")" : "Of \(daysSoFar)"
  }
  public func pagesLine() -> String? {
    bookPages > 0 && comicPages > 0
      ? "Books \(formatJournalCount(bookPages)) · comics \(formatJournalCount(comicPages))" : nil
  }
  public func finishedLine() -> String? {
    if booksLoading { return nil }
    if let soleFinishedTitle { return soleFinishedTitle }
    if waitingForRating > 0 { return "\(waitingForRating) waiting for a rating" }
    return finished > 0 ? "All rated" : nil
  }
  public func paceLine() -> String? {
    millisPerReadingDay.map { "About \(formatJournalMinutes($0)) on a day you read" }
  }
}
extension JournalPeriodOverview {
  public func whatYouRead(timeZone: TimeZone = .current) -> JournalWhatYouRead {
    let start = periodStartEpochMillis
    let end = periodEndEpochMillis
    let items = distinctBy(activeItems + finishedItems) { textKey($0.item.itemId) }.map { summary in
      let events = summary.events.inPeriod(start, end)
      let sessions = summary.sessions.overlappingPeriod(start, end)
      let millis = sessions.reduce(Int64(0)) { $0 + $1.activeDurationWithin(start, end) }
      return JournalReadItem(
        summary: summary, readingMillis: millis,
        readingDays: Set(
          events.map { $0.localDayKey(timeZone: timeZone) }
            + sessions.flatMap { $0.activeDayKeys(start, end, timeZone: timeZone) }
        ).count, pages: journalItemPages(events, sessions, millis),
        finishedAtEpochMillis: summary.finishedAtWithin(
          startEpochMillis: start, endEpochMillis: end))
    }.sorted {
      if $0.readingMillis != $1.readingMillis { return $0.readingMillis > $1.readingMillis }
      if $0.pages != $1.pages { return $0.pages > $1.pages }
      return $0.summary.lastActivityAtEpochMillis > $1.summary.lastActivityAtEpochMillis
    }
    func opened(_ i: JournalReadItem) -> Bool {
      i.finishedAtEpochMillis == nil && i.readingMillis < 300_000
        && (i.readingMillis > 0 || i.pages == 0)
    }
    return JournalWhatYouRead(read: items.filter { !opened($0) }, opened: items.filter(opened))
  }
  public func summary(_ nowEpochMillis: Int64, loading: Bool = false, timeZone: TimeZone = .current)
    -> JournalSummary
  {
    let c = calendarIn(timeZone)
    let today = c.startOfDay(for: journalDate(nowEpochMillis))
    let first = c.startOfDay(for: journalDate(periodStartEpochMillis))
    let end = c.startOfDay(for: journalDate(periodEndEpochMillis))
    let current = today >= first && today < end
    let days = activityDays.filter { $0.heatValue > 0 }
    let soFar =
      today < first
      ? 0
      : (c.dateComponents([.day], from: first, to: current ? today : end).day ?? 0)
        + (current ? 1 : 0)
    let fields = c.dateComponents([.year, .month, .day], from: today)
    let utc = calendarIn(.gmt).date(from: fields) ?? today
    let epoch = journalMillis(utc) / 86_400_000
    var byDay: [Int64: JournalActivityDay] = [:]
    for day in days { byDay[day.epochDay] = day }
    var run: JournalReadingRun?
    if current, let last = byDay[epoch] ?? byDay[epoch - 1] {
      var first = last
      while let prior = byDay[first.epochDay - 1] { first = prior }
      let length = Int(last.epochDay - first.epochDay + 1)
      if length >= 2 { run = JournalReadingRun(length: length, first: first, last: last) }
    }
    let longest = longestReadingRun(days)
    return JournalSummary(
      readingMillis: stats.readingTimeMillis, readingDays: days.count, daysSoFar: soFar,
      isCurrent: current, currentRun: run, longestRun: (longest?.length ?? 0) >= 2 ? longest : nil,
      finished: loading ? stats.booksFinished + stats.comicsFinished : finishedItems.count,
      waitingForRating: loading ? 0 : finishedItems.filter { $0.entry?.rating == nil }.count,
      soleFinishedTitle: !loading && finishedItems.count == 1
        ? finishedItems.first?.item.displayTitle : nil, bookMillis: stats.bookReadingTimeMillis,
      comicMillis: stats.comicReadingTimeMillis, pages: stats.pagesRead,
      bookPages: stats.bookPagesRead, comicPages: stats.comicPagesRead, booksLoading: loading)
  }
  public var showsMostRead: Bool { !finishedItems.isEmpty }
  public func pagesBars(timeZone: TimeZone = .current) -> [JournalPagesBar] {
    if period == .YEAR {
      return (0..<12).map { month in
        JournalPagesBar(
          label: shortMonthName(month), name: longMonthName(month),
          pages: activityDays.filter { $0.month == month }.reduce(0) { $0 + $1.pagesRead })
      }
    }
    let c = calendarIn(timeZone)
    let start = journalDate(periodStartEpochMillis)
    var byDay: [Int: JournalActivityDay] = [:]
    for day in activityDays { byDay[day.dayOfMonth] = day }
    return (c.range(of: .day, in: .month, for: start) ?? 1..<1).compactMap { day in
      guard let date = c.date(byAdding: .day, value: day - 1, to: start) else { return nil }
      return JournalPagesBar(
        label: String(day), name: journalDateText(journalMillis(date), "EEE d MMM", timeZone),
        pages: byDay[day]?.pagesRead ?? 0)
    }
  }
}
public struct JournalPagesBar: Hashable, Sendable {
  public let label: String
  public let name: String
  public let pages: Int
}
public func formatJournalCount(_ value: Int) -> String {
  if value >= 10_000 {
    return (javaFixedDecimal(Double(value) / 1_000, digits: 1) + "K").replacingOccurrences(
      of: ".0K", with: "K", options: .literal)
  }
  let formatter = NumberFormatter()
  formatter.locale = Locale(identifier: "en_US")
  formatter.numberStyle = .decimal
  formatter.maximumFractionDigits = 0
  formatter.roundingMode = .halfEven
  return formatter.string(from: NSNumber(value: value)) ?? String(value)
}
public func formatJournalReadingTime(_ millis: Int64) -> String {
  millis < 36_000_000
    ? formatJournalMinutes(millis) : "\(Int64(floor(Double(millis) / 3_600_000 + 0.5))) h"
}
public func journalReadingHours(_ buckets: [JournalTimeBucket]) -> (Int, Int)? {
  guard buckets.count == 24 else { return nil }
  let total = buckets.reduce(Int64(0)) { $0 + $1.totalMillis }
  guard total > 0 else { return nil }
  for length in 1...6 {
    var best: (Int, Int64)?
    for start in 0..<24 {
      let millis = (0..<length).reduce(Int64(0)) { $0 + buckets[(start + $1) % 24].totalMillis }
      if Double(millis) >= Double(total) * 0.6 && (best == nil || millis > (best?.1 ?? 0)) {
        best = (start, millis)
      }
    }
    if let best { return (best.0, length) }
  }
  return nil
}
public func journalReadingHoursLabel(_ buckets: [JournalTimeBucket]) -> String {
  guard let (start, length) = journalReadingHours(buckets) else { return "Spread across the day" }
  func hour(_ value: Int) -> String { String(format: "%02d:00", value) }
  return length == 1
    ? "Mostly around \(hour(start))" : "Mostly \(hour(start))–\(hour((start + length) % 24))"
}
public func journalBusiestMonth(_ buckets: [JournalTimeBucket]) -> Int? {
  guard let max = buckets.map(\.totalMillis).max(), max > 0 else { return nil }
  return buckets.first { $0.totalMillis == max }?.key
}
extension JournalSnapshot {
  public var booksLoading: Bool {
    itemSummaries.isEmpty && (!events.isEmpty || !sessions.isEmpty || !entries.isEmpty)
  }
}
extension JournalMostReadGroup {
  public var barsCompare: Bool { Set(rows.map { $0.row.count }).count > 1 }
}

extension JournalPagesBar {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label) && textKey(lhs.name) == textKey(rhs.name)
      && lhs.pages == rhs.pages
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.label))
    hasher.combine(textKey(self.name))
    hasher.combine(self.pages)
  }
}

extension JournalSummary {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.readingMillis == rhs.readingMillis && lhs.readingDays == rhs.readingDays
      && lhs.daysSoFar == rhs.daysSoFar && lhs.isCurrent == rhs.isCurrent
      && lhs.currentRun == rhs.currentRun && lhs.longestRun == rhs.longestRun
      && lhs.finished == rhs.finished && lhs.waitingForRating == rhs.waitingForRating
      && lhs.soleFinishedTitle.map(textKey) == rhs.soleFinishedTitle.map(textKey)
      && lhs.bookMillis == rhs.bookMillis && lhs.comicMillis == rhs.comicMillis
      && lhs.pages == rhs.pages && lhs.bookPages == rhs.bookPages
      && lhs.comicPages == rhs.comicPages && lhs.booksLoading == rhs.booksLoading
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.readingMillis)
    hasher.combine(self.readingDays)
    hasher.combine(self.daysSoFar)
    hasher.combine(self.isCurrent)
    hasher.combine(self.currentRun)
    hasher.combine(self.longestRun)
    hasher.combine(self.finished)
    hasher.combine(self.waitingForRating)
    hasher.combine(self.soleFinishedTitle.map(textKey))
    hasher.combine(self.bookMillis)
    hasher.combine(self.comicMillis)
    hasher.combine(self.pages)
    hasher.combine(self.bookPages)
    hasher.combine(self.comicPages)
    hasher.combine(self.booksLoading)
  }
}
