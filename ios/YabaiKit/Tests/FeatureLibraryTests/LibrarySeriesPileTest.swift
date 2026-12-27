import CoreModel
import Testing
@testable import FeatureLibrary

struct LibrarySeriesPileTest {
  private let finished = ItemProgressSummary(label: "Finished", fraction: 1)
  private let half = ItemProgressSummary(label: "Resume", fraction: 0.5, lastReadAtEpochMillis: 42)

  private func series(_ size: Int) -> [ReadableItem] {
    (1...size).map { number in
      ReadableItem(id: "\(number)", sourceType: .KAVITA, libraryId: "library",
                   title: "Neon Ronin #\(number)", format: .CBZ,
                   comicMetadata: .init(series: "Neon Ronin", issueNumber: "\(number)"))
    }
  }

  @Test func untouchedPilesHaveFirstIssueAndOnePartPerIssueThrough24() throws {
    #expect(librarySeriesPile(issues: [], progressByItemId: [:], isLoading: true).isLoading)
    for size in [1, 2, 24, 25, 300] {
      let issues = series(size)
      let books = librarySeriesPile(issues: issues, progressByItemId: [:]).books
      #expect(books.map(\.item) == Array(issues.prefix(12)))
      #expect(books.allSatisfy { $0.entry.series?.count == size })
      let words = libraryPileWords(try #require(books.first))
      #expect(words.title == "Neon Ronin" && words.action == "Read")
      #expect(words.series?.count == (size <= 24 ? size : nil))
    }
  }

  @Test func unreadFirstStartsWithLatestThenWrapsAndReversesFinished() throws {
    let issues = series(7)
    let progress: ModelStringMap<ItemProgressSummary> = ["2": finished, "3": half.copy { $0.lastReadAtEpochMillis = 1 },
                                    "5": half, "6": finished]
    func grid(_ unread: Bool, _ searching: Bool) -> [ReadableItem] {
      librarySeriesGrid(visible: issues, progressByItemId: progress, unreadFirst: unread, searching: searching)
    }
    let pile = librarySeriesPile(issues: issues, progressByItemId: progress)
    #expect(grid(true, false).map(\.id) == ["5", "7", "1", "3", "4", "6", "2"])
    #expect(grid(true, false) == pile.books.map(\.item))
    let words = libraryPileWords(try #require(pile.books.first))
    #expect(words.line == "Issue 5 of 7" && words.action == "Continue" && words.series?.index == 4)
    #expect(grid(false, false) == issues && grid(true, true) == issues)
  }

  @Test func finishingAdvancesThenReturnsToGap() {
    let issues = series(4)
    var progress: ModelStringMap<ItemProgressSummary> = ["1": finished, "3": finished]
    let pile = librarySeriesPile(issues: issues, progressByItemId: progress)
    #expect(!pile.keepFront && pile.books.first?.item.id == "4")
    progress["4"] = finished
    #expect(librarySeriesPile(issues: issues, progressByItemId: progress).books.first?.item.id == "2")
    #expect(librarySeriesStack(issues: issues, progressByItemId: progress)?.front.id == "2")
  }

  @Test func onlyOpenedIsStillNextForStackToo() throws {
    let issues = series(4)
    let opened = ItemProgressSummary(label: "Page 1 of 24", fraction: 1.0 / 24, currentPage: 1,
                                     pageCount: 24, lastReadAtEpochMillis: 99)
    let progress: ModelStringMap<ItemProgressSummary> = ["1": finished, "2": half, "4": opened]
    #expect(librarySeriesPile(issues: issues, progressByItemId: progress).books.first?.item.id == "2")
    #expect(librarySeriesStack(issues: issues, progressByItemId: progress)?.front.id == "2")
    let next = librarySeriesPile(issues: issues, progressByItemId: ["1": finished, "2": opened])
    let words = libraryPileWords(try #require(next.books.first))
    #expect(words.action == "Read" && words.facts.first == "Up next")
  }

  @Test func finishedStartsAgainWhileGridReverses() throws {
    let issues = series(3)
    let read = ModelStringMap(issues.map { ($0.id, half.copy { $0.isFinished = true }) })
    let pile = librarySeriesPile(issues: issues, progressByItemId: read)
    #expect(pile.books.first?.item == issues.first)
    let first = try #require(pile.books.first)
    #expect(libraryPileWords(first).action == "Read again")
    let grid = librarySeriesGrid(visible: issues, progressByItemId: read, unreadFirst: true, searching: false)
    #expect(grid == Array(issues.reversed()))
  }

  @Test func longSeriesIncludesEveryIssueButDetailsAreBounded() throws {
    let issues = series(300)
    let progress = ModelStringMap(issues.map { ($0.id, half) })
    var lookups = 0
    let pile = librarySeriesPile(issues: issues, progressByItemId: progress) { _, _ in
      lookups += 1
      return 60_000
    }
    #expect(lookups == 12)
    let long = series(214)
    var statuses = ModelStringMap(long.prefix(11).map { ($0.id, finished) })
    statuses["12"] = half
    let front = try #require(librarySeriesPile(issues: long, progressByItemId: statuses).books.first)
    let words = libraryPileWords(front)
    #expect(words.series == nil && words.facts.contains("12 of 214"))
    #expect(abs(words.share - 11.5 / 214) < 0.00001)
    let last = try #require(pile.books.last)
    #expect(abs(libraryPileWords(last).share - 0.5) < 0.00001)
    let newer = libraryPileWords(front.copy { $0.progress = finished })
    #expect(abs(newer.share - 12.0 / 214) < 0.00001)
  }

  @Test func onlyUnrequestedIssuesUntilEveryMissingIssueIsQueued() {
    let missing = series(10)
    let one = librarySeriesDownloadBatch(missing: missing, queued: ["1"], active: [])
    #expect(one.items == Array(missing.dropFirst()) && !one.active)
    let two = librarySeriesDownloadBatch(missing: missing, queued: ["1"], active: ["2"])
    #expect(two.items == Array(missing.dropFirst(2)) && !two.active)
    let queued = ModelStringSet(missing.dropFirst().map(\.id))
    let all = librarySeriesDownloadBatch(missing: missing, queued: queued, active: ["1"])
    #expect(all.items == missing && all.active)
    let empty = librarySeriesDownloadBatch(missing: [], queued: queued, active: [])
    #expect(empty.items.isEmpty && !empty.active)
  }

  @Test func onlyMissingUnreadUnlessAllRead() {
    let issues = series(4)
    let local: ModelStringSet = ["2", "other"]
    let progress: ModelStringMap<ItemProgressSummary> = ["1": finished, "3": half]
    #expect(librarySeriesMissing(issues: issues, progress: progress, onDevice: local) == Array(issues.dropFirst(2)))
    #expect(librarySeriesMissing(issues: issues, progress: progress, onDevice: ["2","3","4","other"]).isEmpty)
    let read = ModelStringMap(issues.map { ($0.id, finished) })
    #expect(librarySeriesMissing(issues: issues, progress: read, onDevice: local) == issues.filter { $0.id != "2" })
    #expect(librarySeriesMissing(issues: issues, progress: [:], onDevice: []) == issues)
  }

  @MainActor @Test func finishingChosenBookResetsFrontEvenIfOrderStaysAndShortBarUsesOverallShare() throws {
    let page = LibraryFoldPage()
    let issues = series(2)
    let pile = librarySeriesPile(issues: issues, progressByItemId: [:])
    page.update(pile)
    page.pile.show(1)
    var books = pile.books
    books[1].progress = half
    page.update(.init(books: books, keepFront: false))
    #expect(page.pile.settled == 1)
    let words = try #require(page.words.last)
    #expect(words.progressParts(width: 14) == [0, 0.5])
    #expect(words.progressParts(width: 13) == [0.25])
    books[1].progress = finished
    page.update(.init(books: books, keepFront: false))
    #expect(page.pile.settled == 0)
  }
}
