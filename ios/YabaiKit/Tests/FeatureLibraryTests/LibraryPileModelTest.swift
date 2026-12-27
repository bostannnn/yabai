import CoreModel
import Testing
@testable import FeatureLibrary

struct LibraryPileModelTest {
  @Test("the reading order's book lies in front, and no book lies there twice")
  func readingOrder() {
    let entries = [entry("a"), entry("b"), entry("c")]
    #expect(libraryPileOf(entries: entries, order: nil).books.map(\.item.id) == ["a", "b", "c"])
    let known = libraryPileOf(entries: entries, order: order("c"))
    #expect(known.books.map(\.item.id) == ["c", "a", "b"])
    #expect(known.books.map { $0.order != nil } == [true, false, false])
    let new = libraryPileOf(entries: entries, order: order("new"))
    #expect(new.books.map(\.item.id) == ["new", "a", "b", "c"])
  }

  @Test("twelve books at most, the reading order's one among them")
  func twelve() {
    let many = (0..<20).map { entry("book\($0)") }
    #expect(libraryPileOf(entries: many, order: nil).books.count == 12)
    let ordered = libraryPileOf(entries: many, order: order("new")).books
    #expect(ordered.count == 12)
    #expect(ordered.first?.item.id == "new")
  }

  @Test("a book says who wrote it, how far you are and what is left")
  func bookFacts() {
    let words = words(entry("a", progress(0.42, 126, 300)), timeLeft: 95 * 60_000)
    #expect(words.title == "Book a")
    #expect(words.line == "Oona Fitch")
    #expect(words.facts == ["42%", "Page 126 of 300", "1 h 35 min left"])
    #expect(words.action == "Continue")
    #expect(words.series == nil)
    #expect(words.spoken == "Book a, Oona Fitch, 42%, Page 126 of 300, 1 h 35 min left")
  }

  @Test("an issue says which one of its series it is, and how many wait after it")
  func issueFacts() {
    let series = LibraryPileSeries(read: [1, 1, 1, 0.42, 0, 1, 0, 0], index: 3)
    let words = words(issue("4", series, progress: progress(0.42, 14, 33)))
    #expect(words.title == "Neon Ronin")
    #expect(words.line == "Issue 4 of 8")
    #expect(words.series == series)
    #expect(words.facts == ["42%", "Page 14 of 33", "3 more after it"])
  }

  @Test("an issue nobody has opened is up next, and the last one says so")
  func last() {
    let last = LibraryPileSeries(read: [1, 1, 0], index: 2)
    let words = words(issue("3", last), pages: 28)
    #expect(words.facts == ["Up next", "28 pages", "The last one"])
    #expect(words.action == "Read")
    #expect(words.share == 0)
  }

  @Test("numbers that don't count the series are left out")
  func numbering() {
    let late = LibraryPileSeries(read: Array(repeating: 0, count: 11), index: 4)
    #expect(words(issue("104", late)).line == "Issue 104")
    #expect(words(issue("3", nil, title: "The Long Eclipse")).line == "The Long Eclipse")
    let long = LibraryPileSeries(read: Array(repeating: 0, count: 250), index: 4)
    #expect(words(issue("5", long)).series == nil)
  }

  @Test("the reading order's book has the order's words")
  func orderWords() {
    let words = libraryPileWords(LibraryPileBook(entry: entry("a"), order: order("a")))
    #expect(words.line == "Next in The Long Eclipse · 7 of 14")
    #expect(words.facts == ["Then Neon Ronin #13"])
    #expect(words.spoken.hasPrefix("Book a, Next in The Long Eclipse"))
    let begun = libraryPileWords(LibraryPileBook(
      entry: entry("a", progress(0.5, 5, 10)), order: order("a")))
    #expect(begun.facts == ["50%", "Page 5 of 10"])
  }

  @Test func fullBylineGivesWriterUntilSeriesSizeIsKnown() {
    var entry = issue("12", nil, progress: progress(0.5, 4, 8))
    entry.item.comicMetadata = .init(series: "Ink", issueNumber: "12", writers: ["Al"])
    var book = LibraryPileBook(entry: entry, timeLeftMillis: 360_000, fullByline: true)
    #expect(libraryPileWords(book).line == "Al")
    book.entry.series = .init(read: Array(repeating: 0, count: 25), index: 11)
    #expect(libraryPileWords(book).line == "Issue 12 of 25")
    #expect(libraryPileWords(book).facts.last == "6 min left")
  }

  @Test func seriesOpensInsteadOfStartingReader() throws {
    var entry = issue("1", nil)
    entry.item.id = try seriesContainerId(sourceType: .KAVITA, seriesKey: "ink")
    #expect(words(entry).action == "Open")
  }

  @Test func partsVolumesAndPageCounts() {
    let parts = LibraryPileSeries(read: Array(repeating: 0, count: 24), index: 14)
    #expect(words(issue("V3", parts)).line == "Volume 3 of 24")
    #expect(words(issue("4.5", parts)).line == "15 of 24")
    #expect(words(issue(" 4.0 ", parts)).line == "Issue 4 of 24")
    #expect(words(issue("15", parts)).series == parts)
    #expect(words(issue("15", parts), pages: 1).facts == ["Up next", "1 page", "9 more after it"])
    let long = LibraryPileSeries(read: parts.read + [0], index: 14)
    #expect(words(issue("15", long)).series == nil)
    #expect(words(entry("a"), pages: 212).facts == ["Not started", "212 pages"])
    #expect(words(entry("a"), pages: 0).facts == ["Not started"])
  }

  @Test func literalIdsAndExplicitProgressOverride() {
    let read = entry("é", progress(0.5, 5, 10))
    let other = entry("e\u{301}", progress(0.5, 5, 10))
    let pile = libraryPileOf(entries: [read, other], order: order(other.item.id), isLoading: true)
    #expect(pile.books.map(\.entry) == [other, read])
    #expect(pile.isLoading)
    #expect(words(read) != words(other))
    #expect(libraryPileWords(LibraryPileBook(entry: read, progress: nil)).action == "Read")
  }

  @Test func singleIssueDoesNotCountItself() {
    let alone = LibraryPileSeries(read: [0], index: 0)
    let result = words(issue("1", alone), pages: 28)
    #expect(result.line == "Issue 1")
    #expect(result.facts == ["Up next", "28 pages", "The only issue"])
    #expect(words(issue("v1", alone), pages: 28).facts.last == "The only volume")
  }

  private func words(_ entry: LibraryPileEntry, timeLeft: Int64? = nil, pages: Int? = nil) -> LibraryPileWords {
    libraryPileWords(LibraryPileBook(entry: entry, pageCount: pages, timeLeftMillis: timeLeft))
  }

  private func entry(_ id: String, _ progress: ItemProgressSummary? = nil) -> LibraryPileEntry {
    LibraryPileEntry(item: book(id), progress: progress, lastReadAtEpochMillis: 0)
  }

  private func order(_ id: String) -> LibraryReadingOrderCard {
    LibraryReadingOrderCard(
      item: book(id), progress: nil, overline: "Next in The Long Eclipse · 7 of 14", readLabel: "Read",
      thenLine: "Then Neon Ronin #13", onRead: {}, onOpenList: {})
  }

  private func book(_ id: String) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "local", remoteId: id, title: "Book \(id)",
      format: .EPUB, bookMetadata: BookMetadata(authors: ["Oona Fitch"]))
  }

  private func issue(
    _ number: String, _ series: LibraryPileSeries?, title: String? = nil, progress: ItemProgressSummary? = nil
  ) -> LibraryPileEntry {
    let item = ReadableItem(
      id: "issue\(number)", sourceType: .KAVITA, libraryId: "comics", remoteId: number,
      title: "Neon Ronin \(number)", format: .CBZ,
      comicMetadata: ComicMetadata(series: "Neon Ronin", issueTitle: title, issueNumber: number))
    return LibraryPileEntry(item: item, progress: progress, lastReadAtEpochMillis: 0, series: series)
  }

  private func progress(_ fraction: Float, _ page: Int, _ pages: Int) -> ItemProgressSummary {
    ItemProgressSummary(label: "Resume on page \(page)", fraction: fraction, currentPage: page, pageCount: pages)
  }
}
