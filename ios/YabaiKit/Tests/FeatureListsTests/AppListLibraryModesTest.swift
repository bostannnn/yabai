import CoreModel
import FeatureLists
import Testing

struct AppListLibraryModesTest {
  private func issue(_ id: String, _ number: String, series: String = "series-7") -> ReadableItem {
    ReadableItem(id: id, sourceType: .KAVITA, libraryId: "kavita:library:1", remoteId: id,
                 remoteFileType: series, title: "Akira \(number)", format: .CBZ,
                 comicMetadata: ComicMetadata(series: "Akira", issueNumber: number))
  }

  @Test("a picked series goes into a list as its issues, in issue order, each once")
  func aPickedSeriesGoesIntoAListAsItsIssuesInIssueOrderEachOnce() throws {
    let second = issue("issue-2", "2")
    let first = issue("issue-1", "1")
    let other = issue("other-1", "1", series: "series-9")
    let key = try #require(first.seriesGroupKey())
    let series = ReadableItem(
      id: try seriesContainerId(sourceType: .KAVITA, seriesKey: key), sourceType: .KAVITA,
      libraryId: first.libraryId, title: "Akira", format: .CBZ)
    let book = ReadableItem(id: "grimmory:item:3", sourceType: .GRIMMORY, libraryId: "g", title: "Book", format: .EPUB)
    let books = try [book, series, first].withSeriesIssues(catalog: [second, other, first, series])
    #expect(books.map(\.id) == ["grimmory:item:3", "issue-1", "issue-2"])
  }

  @Test("picks without a series stay as they are")
  func picksWithoutASeriesStayAsTheyAre() throws {
    let first = issue("issue-1", "1")
    #expect(try [first].withSeriesIssues(catalog: []) == [first])
  }

  @Test("a magic shelf keeps the filters' rules without Source")
  func aMagicShelfKeepsTheFiltersRulesWithoutSource() {
    let rules = LibraryFilterState(readingStatuses: [.IN_PROGRESS]).toListRules(.GRIMMORY)
    let shelf = rules.forMagicShelf()
    #expect(shelf.rules.map(\.field) == [.Status])
    #expect(shelf.fitsMagicShelf)
  }

  @Test("Done adds new picks and takes out the list's books that were unpicked")
  func doneAddsNewPicksAndTakesOutTheListsBooksThatWereUnpicked() throws {
    let kept = issue("issue-1", "1"), dropped = issue("issue-2", "2")
    let added = issue("issue-3", "3"), notShown = issue("issue-4", "4")
    let change = try addingChange(
      picked: [kept, added], shown: [kept, dropped, added], inList: ["issue-1", "issue-2", "issue-4"],
      catalog: [kept, dropped, added, notShown])
    #expect(change.added.map(\.id) == ["issue-3"])
    #expect(change.removed.map(\.id) == ["issue-2"])
  }

  @Test func addedLiteralIdsAndUnexpandedDuplicatesStayDistinct() throws {
    let a = issue("local:café", "1"), b = issue("local:cafe\u{301}", "2")
    let change = try addingChange(picked: [b, b], shown: [a], inList: [a.id], catalog: [a, b])
    #expect(change.added.map { textKey($0.id) } == [textKey(b.id), textKey(b.id)])
    #expect(change.removed.map { textKey($0.id) } == [textKey(a.id)])
  }
}
