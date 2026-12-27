import CoreModel
import Foundation

public struct LibraryPileEntry: Hashable, Sendable, ModelCopying {
  public var item: ReadableItem
  public var progress: ItemProgressSummary?
  public var lastReadAtEpochMillis: Int64
  public var series: LibraryPileSeries?

  public init(
    item: ReadableItem, progress: ItemProgressSummary?, lastReadAtEpochMillis: Int64,
    series: LibraryPileSeries? = nil
  ) {
    self.item = item
    self.progress = progress
    self.lastReadAtEpochMillis = lastReadAtEpochMillis
    self.series = series
  }
}

public struct LibraryPileSeries: Hashable, Sendable {
  public let read: [Float]
  public let index: Int
  private let total: Float
  public init(read: [Float], index: Int, total: Float? = nil) {
    self.total = total ?? read.reduce(0, +)
    self.read = read
    self.index = index
  }
  public var count: Int { read.count }
  public func overallShare(current: Float) -> Float {
    guard read.indices.contains(index) else { return current }
    return clamped((total - read[index] + current) / Float(count), 0, 1)
  }
  public var unreadAfter: Int {
    read.dropFirst(clamped(index, -1, count) + 1).count { $0 < 1 }
  }
}

public struct LibraryPile: Sendable {
  public let books: [LibraryPileBook]
  public let isLoading: Bool
  public let keepFront: Bool
  public let description: String
  public init(books: [LibraryPileBook] = [], isLoading: Bool = false,
              keepFront: Bool = true, description: String = "In progress") {
    self.keepFront = keepFront
    self.description = description
    self.books = books
    self.isLoading = isLoading
  }
}

public struct LibraryPileBook: Sendable, ModelCopying {
  public var entry: LibraryPileEntry
  public var progress: ItemProgressSummary?
  public var pageCount: Int?
  public var timeLeftMillis: Int64?
  public var order: LibraryReadingOrderCard?
  public var fullByline: Bool
  public var item: ReadableItem { entry.item }

  public init(
    entry: LibraryPileEntry, pageCount: Int? = nil, timeLeftMillis: Int64? = nil,
    order: LibraryReadingOrderCard? = nil, fullByline: Bool = false
  ) {
    self.init(entry: entry, progress: entry.progress, pageCount: pageCount,
              timeLeftMillis: timeLeftMillis, order: order, fullByline: fullByline)
  }

  public init(
    entry: LibraryPileEntry, progress: ItemProgressSummary?, pageCount: Int? = nil,
    timeLeftMillis: Int64? = nil, order: LibraryReadingOrderCard? = nil, fullByline: Bool = false
  ) {
    self.entry = entry
    self.progress = progress
    self.pageCount = pageCount
    self.timeLeftMillis = timeLeftMillis
    self.fullByline = fullByline
    self.order = order
  }
}

public let libraryPileMost = 12

public func libraryPileOf(
  entries: [LibraryPileEntry], order: LibraryReadingOrderCard?, isLoading: Bool = false,
  detail: (LibraryPileEntry) -> LibraryPileBook = { LibraryPileBook(entry: $0) }
) -> LibraryPile {
  var books: [LibraryPileBook] = []
  if let order {
    let entry = entries.first { textEquals($0.item.id, order.item.id) }
      ?? LibraryPileEntry(item: order.item, progress: order.progress,
                          lastReadAtEpochMillis: order.progress?.lastReadAtEpochMillis ?? 0)
    books.append(detail(entry).copy { $0.order = order })
  }
  let first = books.first?.item.id
  for entry in entries {
    if books.count == libraryPileMost { break }
    if let first, textEquals(entry.item.id, first) { continue }
    books.append(detail(entry))
  }
  return LibraryPile(books: books, isLoading: isLoading)
}

public struct LibraryPileWords: Equatable, Sendable {
  public let title: String
  public let line: String?
  public let share: Float
  public let series: LibraryPileSeries?
  public let facts: [String]
  public let action: String
  public let spoken: String

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.title, rhs.title) && lhs.line.map(textKey) == rhs.line.map(textKey)
      && lhs.share == rhs.share && lhs.series == rhs.series
      && lhs.facts.elementsEqual(rhs.facts, by: textEquals)
      && textEquals(lhs.action, rhs.action) && textEquals(lhs.spoken, rhs.spoken)
  }
}

private let mostParts = 24

public func libraryPileWords(_ book: LibraryPileBook) -> LibraryPileWords {
  libraryPileWords(book, locale: .current)
}

func libraryPileWords(_ book: LibraryPileBook, locale: Locale) -> LibraryPileWords {
  let series = book.entry.series.flatMap { $0.read.indices.contains($0.index) ? $0 : nil }
  let title = book.item.libraryPrimaryText()
  let line = book.order?.overline ?? book.item.placeLine(series, fullByline: book.fullByline, locale: locale)
  let current = book.progress?.isComplete == true ? 1 : clamped(book.progress?.fraction ?? 0, 0, 1)
  let long = (series?.count ?? 0) > mostParts
  let facts = book.facts(series: series, locale: locale)
  return LibraryPileWords(
    title: title, line: line, share: long ? series?.overallShare(current: current) ?? current : current,
    series: long ? nil : series, facts: facts, action: book.action,
    spoken: ([title, line].compactMap { $0 } + facts).joined(separator: ", "))
}

private extension LibraryPileSeries {
  func position(_ locale: Locale) -> String {
    "\(libraryIntegerLabel(index + 1, locale: locale)) of \(libraryIntegerLabel(count, locale: locale))"
  }
  func waitingLabel(_ kind: String) -> String {
    if count == 1 { return "The only \(kind)" }
    let waiting = unreadAfter
    if waiting > 0 { return "\(waiting) more after it" }
    if index == count - 1 { return "The last one" }
    return read.allSatisfy { $0 == 1 } ? "All \(count) read" : "The last unread"
  }
}

private extension LibraryPileBook {
  var started: Bool { progress.readingStatus() == .IN_PROGRESS }

  var action: String {
    if let order { return order.readLabel }
    if item.isSeriesContainer() { return "Open" }
    if progress?.isComplete == true { return "Read again" }
    return started ? "Continue" : "Read"
  }

  func facts(series: LibraryPileSeries?, locale: Locale) -> [String] {
    let left: String?
    if !fullByline, let series, series.count > mostParts { left = series.position(locale) }
    else if started, let timeLeftMillis { left = libraryReadingTimeLeftLabel(timeLeftMillis) }
    else { left = series?.waitingLabel(item.comicMetadata?.volumeNumber() == nil ? "issue" : "volume") }
    let complete = progress?.isComplete == true
    if !complete, started, let progress {
      return [try? progress.percentLabel, progress.shortPlace(), left].compactMap { $0 }
    }
    if !complete, let then = order?.thenLine { return [then] }
    let pages = pageCount.flatMap { count -> String? in
      guard count > 0 else { return nil }
      return count == 1 ? "1 page" : "\(libraryIntegerLabel(count, locale: locale)) pages"
    }
    let status = complete ? "Read" : (series == nil ? "Not started" : "Up next")
    return [status, pages, left].compactMap { $0 }
  }
}

private extension ReadableItem {
  func placeLine(_ series: LibraryPileSeries?, fullByline: Bool, locale: Locale) -> String? {
    let issue = issueLabel(locale)
    if fullByline, kind == .COMIC, series == nil || issue == nil { return comicMetadata?.writers.first }
    guard let series else { return librarySecondaryText() }
    if !fullByline && series.count > mostParts { return issue?.label ?? librarySecondaryText() }
    guard let issue else { return librarySecondaryText() ?? series.position(locale) }
    return issue.number > series.count || series.count == 1 ? issue.label : "\(issue.label) of \(series.count)"
  }

  func issueLabel(_ locale: Locale) -> (label: String, number: Int)? {
    guard kind == .COMIC, let metadata = comicMetadata else { return nil }
    if let volume = metadata.volumeNumber() {
      return kotlinIntOrNull(volume).map { (comicVolumeLabel(libraryIntegerLabel($0, locale: locale)), $0) }
    }
    guard var raw = metadata.issueNumber.map(trimmed) else { return nil }
    // Kotlin's toFloatOrNull accepts JVM floating-point suffixes.
    if let last = raw.last, "fFdD".contains(last) { raw.removeLast() }
    guard let value = Float(raw), value > 0, value.truncatingRemainder(dividingBy: 1) == 0
    else { return nil }
    let number = kotlinInt(Double(value))
    return ("Issue \(libraryIntegerLabel(number, locale: locale))", number)
  }
}

internal func libraryReadingTimeLeftLabel(_ millis: Int64) -> String {
  let minutes = (millis &+ 30_000) / 60_000
  if minutes < 1 { return "Under a minute left" }
  if minutes < 60 { return "\(minutes) min left" }
  let hours = minutes / 60
  let rest = minutes % 60
  return rest == 0 || hours >= 10 ? "\((minutes &+ 30) / 60) h left" : "\(hours) h \(rest) min left"
}
extension ItemProgressSummary {
  fileprivate func chapterLabel() -> String? {
    guard let chapter, let count = chapterCount, count > 0 else { return nil }
    return "Chapter \(chapter) of \(count)"
  }
  fileprivate func pageLabel() -> String? {
    guard let count = pageCount, count > 0 else { return nil }
    let page = clamped(
      currentPage ?? max(1, kotlinInt(Double(clamped(fraction, 0, 1) * Float(count)))), 1, count)
    return "Page \(page) of \(count)"
  }
  func shortPlace() -> String? { chapterLabel() ?? pageLabel() }
}
