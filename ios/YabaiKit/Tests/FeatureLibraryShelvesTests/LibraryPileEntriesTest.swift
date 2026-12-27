import CoreModel
import FeatureLibrary
import Testing
@testable import FeatureLibraryShelves

struct LibraryPileEntriesTest {
  @Test("one issue lies there for each series, the one being read")
  func oneIssue() {
    let result = pile(
      (1...4).map { issue("ronin", $0) },
      ["ronin1": progress(1, at: 100), "ronin2": progress(0.4, at: 300),
       "ronin3": progress(0.1, at: 200)])
    #expect(result.map(\.item.id) == ["ronin2"])
    #expect(result.first?.series?.index == 1)
    #expect(result.first?.series?.read == [1, 0.4, 0.1, 0])
    #expect(result.first?.series?.unreadAfter == 2)
  }

  @Test("a finished issue leaves its place to the next one")
  func nextIssue() throws {
    let result = pile(
      [issue("ronin", 1), issue("ronin", 2), book("novel")],
      ["ronin1": progress(1, at: 300), "novel": progress(0.5, at: 200)])
    #expect(result.map(\.item.id) == ["ronin2", "novel"])
    let first = try #require(result.first)
    #expect(first.progress == nil)
    #expect(first.lastReadAtEpochMillis == 300)
    #expect(result.last?.series == nil)
  }

  @Test("the last read lies in front, twelve at most")
  func mostRecent() {
    let items = (0..<20).map { book("book\($0)") }
    let result = pile(items, ModelStringMap((0..<20).map {
      ("book\($0)", progress(0.5, at: Int64($0) + 1))
    }))
    #expect(result.map(\.item.id) == (0..<12).map { "book\(19 - $0)" })
  }

  @Test("nothing in progress is an empty pile")
  func empty() {
    #expect(pile([book("novel")], ["novel": progress(1, at: 1)]).isEmpty)
  }

  @Test func onlyOpenedIsStillNextAndAloneAddsNoSeries() {
    let issues = (1...3).map { issue("ronin", $0) }
    let opened = progress(0.02, at: 300).copy { $0.currentPage = 1; $0.pageCount = 50 }
    let activity = ["ronin1": progress(1, at: 100), "ronin2": opened] as ModelStringMap<ItemProgressSummary>
    #expect(pile(issues, activity).map(\.item.id) == ["ronin2"])
    #expect(pile(issues, ["ronin1": opened]).isEmpty)
    let books = (1...12).map { book(String($0)) }
    var all = ModelStringMap(books.map { ($0.id, progress(0.5, at: 200)) })
    all["ronin1"] = opened
    #expect(pile(issues + books, all).map(\.item) == books)
  }

  @Test func equalTimesKeepInsertionOrderAcrossShelvesAndAtTheCutoff() {
    let ids = ["z", "a", "é", "e\u{301}", "d", "b", "c", "g", "f", "e", "h"]
    var activity = ModelStringMap(ids.map { ($0, progress(0.5, at: 20)) })
    activity["beta1"] = progress(1, at: 20)
    activity["alpha1"] = progress(1, at: 20)
    let issues = [issue("beta", 1), issue("alpha", 1), issue("alpha", 2), issue("beta", 2)]
    let result = pile(issues + ids.map(book), activity)
    #expect(result.map { textKey($0.item.id) } == (ids + ["beta2"]).map(textKey))
  }

  @Test func newerSeriesActivityPromotesTheIssueStillBeingRead() {
    let items = [issue("a", 1), issue("a", 2), issue("a", 3), book("b")]
    let result = pile(items, [
      "a1": progress(0.4, at: 10), "a2": progress(1, at: 30), "b": progress(0.2, at: 20),
    ])
    #expect(result.map(\.item.id) == ["a1", "b"])
    #expect(result.first?.lastReadAtEpochMillis == 30)
  }

  @Test func lastIssueOnPageOneKeepsActivityEvenWithEmptyShelves() {
    let issues = [issue("ronin", 1), issue("ronin", 2)]
    let opened = progress(0.02, at: 300).copy { $0.currentPage = 1; $0.pageCount = 50 }
    let state = LibraryShelvesStateComputer(seriesContinuationResolver: LibrarySeriesContinuationResolver())
      .compute(.init(selectedSource: .KAVITA, items: issues,
        progressByItemId: ["ronin1": progress(1, at: 100), "ronin2": opened]))
    #expect(state.hasContent)
    #expect(state.allItems() == [issues[1]])
    #expect(state.pile.map(\.item) == [issues[1]])
    #expect(state.pile.first?.lastReadAtEpochMillis == 300)
  }

  @Test func finishingLastLeavesAnEarlierGapOffThePile() {
    let items = (1...3).map { issue("ronin", $0) }
    #expect(pile(items, ["ronin1": progress(1, at: 100), "ronin3": progress(1, at: 200)]).isEmpty)
  }

  @Test func readingStaysEvenWhenLastIsFinished() {
    let items = (1...3).map { issue("ronin", $0) }
    let result = pile(items, ["ronin2": progress(0.4, at: 100), "ronin3": progress(1, at: 200)])
    #expect(result.map(\.item.id) == ["ronin2"])
    #expect(result.first?.lastReadAtEpochMillis == 200)
  }

  private func pile(
    _ items: [ReadableItem], _ progress: ModelStringMap<ItemProgressSummary>
  ) -> [LibraryPileEntry] {
    LibraryShelvesStateComputer(seriesContinuationResolver: LibrarySeriesContinuationResolver())
      .compute(LibraryShelvesInput(selectedSource: .KAVITA, items: items, progressByItemId: progress)).pile
  }

  private func progress(_ fraction: Float, at: Int64) -> ItemProgressSummary {
    ItemProgressSummary(label: "", fraction: fraction, lastReadAtEpochMillis: at, isFinished: fraction == 1)
  }

  private func issue(_ series: String, _ number: Int) -> ReadableItem {
    let id = "\(series)\(number)"
    return ReadableItem(
      id: id, sourceType: .KAVITA, libraryId: "comics", remoteId: id, remoteFileType: series,
      title: "\(series) \(number)", format: .CBZ,
      comicMetadata: ComicMetadata(series: series, issueNumber: "\(number)"))
  }

  private func book(_ id: String) -> ReadableItem {
    ReadableItem(id: id, sourceType: .KAVITA, libraryId: "books", remoteId: id, title: id, format: .EPUB)
  }
}
