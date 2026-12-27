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
  public init(read: [Float], index: Int) {
    self.read = read
    self.index = index
  }
  public var count: Int { read.count }
  public var unreadAfter: Int {
    read.dropFirst(clamped(index, -1, count) + 1).count { $0 < 1 }
  }
}

public struct LibraryPile: Sendable {
  public let books: [LibraryPileBook]
  public let isLoading: Bool
  public init(books: [LibraryPileBook] = [], isLoading: Bool = false) {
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
  public var item: ReadableItem { entry.item }

  public init(
    entry: LibraryPileEntry, pageCount: Int? = nil, timeLeftMillis: Int64? = nil,
    order: LibraryReadingOrderCard? = nil
  ) {
    self.init(entry: entry, progress: entry.progress, pageCount: pageCount,
              timeLeftMillis: timeLeftMillis, order: order)
  }

  public init(
    entry: LibraryPileEntry, progress: ItemProgressSummary?, pageCount: Int? = nil,
    timeLeftMillis: Int64? = nil, order: LibraryReadingOrderCard? = nil
  ) {
    self.entry = entry
    self.progress = progress
    self.pageCount = pageCount
    self.timeLeftMillis = timeLeftMillis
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

public func libraryPileWords(_ book: LibraryPileBook) -> LibraryPileWords {
  let series = book.entry.series.flatMap { $0.count > 1 ? $0 : nil }
  let title = book.item.libraryPrimaryText()
  let line = book.order?.overline ?? book.item.placeLine(series)
  let share = clamped(book.progress?.fraction ?? 0, 0, 1)
  let facts = book.facts(series: series, started: share > 0)
  return LibraryPileWords(
    title: title, line: line, share: share, series: series.flatMap { $0.count <= 24 ? $0 : nil },
    facts: facts, action: book.order?.readLabel ?? (share > 0 ? "Continue" : "Read"),
    spoken: ([title, line].compactMap { $0 } + facts).joined(separator: ", "))
}

private extension LibraryPileBook {
  func facts(series: LibraryPileSeries?, started: Bool) -> [String] {
    let left = (started ? timeLeftMillis.map(libraryReadingTimeLeftLabel) : nil)
      ?? series.map { series in
        let waiting = series.unreadAfter
        return waiting == 0 ? "The last one" : "\(waiting) more after it"
      }
    if started, let progress {
      // percentLabel only throws on NaN, which never passes the positive share check.
      return [try? progress.percentLabel, progress.shortPlace(), left].compactMap { $0 }
    }
    if let then = order?.thenLine { return [then] }
    let pages = pageCount.flatMap { count -> String? in
      guard count > 0 else { return nil }
      return count == 1 ? "1 page" : "\(count) pages"
    }
    return [series == nil ? "Not started" : "Up next", pages, left].compactMap { $0 }
  }
}

private extension ReadableItem {
  func placeLine(_ series: LibraryPileSeries?) -> String? {
    guard let series else { return librarySecondaryText() }
    guard let issue = issueLabel() else {
      return librarySecondaryText() ?? "\(series.index &+ 1) of \(series.count)"
    }
    return issue.number > series.count ? issue.label : "\(issue.label) of \(series.count)"
  }

  func issueLabel() -> (label: String, number: Int)? {
    guard kind == .COMIC, let metadata = comicMetadata else { return nil }
    if let volume = metadata.volumeNumber() {
      return kotlinIntOrNull(volume).map { (comicVolumeLabel(volume), $0) }
    }
    guard var raw = metadata.issueNumber.map(trimmed) else { return nil }
    // Kotlin's toFloatOrNull accepts JVM floating-point suffixes.
    if let last = raw.last, "fFdD".contains(last) { raw.removeLast() }
    guard let value = Float(raw), value > 0, value.truncatingRemainder(dividingBy: 1) == 0
    else { return nil }
    let number = kotlinInt(Double(value))
    return ("Issue \(number)", number)
  }
}
