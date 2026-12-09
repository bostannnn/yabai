import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryBrowseItemsTest {
  @Test("series detail keeps canonical issue order regardless of saved library sort")
  func canonicalIssueOrder() {
    let issue10 = seriesIssue(id: "10", title: "Saga 10", issueNumber: "10")
    let issue2 = seriesIssue(id: "2", title: "Saga 2", issueNumber: "2")
    let issue1 = seriesIssue(id: "1", title: "Saga 1", issueNumber: "1")
    let items = buildVisibleLibraryItems(
      sourceItems: [issue10, issue2, issue1], filterState: LibraryFilterState(), searchQuery: "",
      sortMode: .LAST_READ, lastReadAtEpochMillisByItemId: [issue10.id: 9000, issue2.id: 5000],
      forceSeriesIssueOrder: true)
    #expect(items == [issue1, issue2, issue10])
  }
  @Test("series detail falls back to natural title order when issue metadata is missing")
  func naturalTitleOrder() {
    let issue10 = seriesIssue(id: "10", title: "Batman 10")
    let issue2 = seriesIssue(id: "2", title: "Batman 2")
    let issue1 = seriesIssue(id: "1", title: "Batman 1")
    #expect(
      buildVisibleLibraryItems(
        sourceItems: [issue10, issue2, issue1], filterState: LibraryFilterState(), searchQuery: "",
        sortMode: .TITLE, forceSeriesIssueOrder: true) == [issue1, issue2, issue10])
  }
  @Test("non series browse still uses the selected library sort mode")
  func selectedSort() {
    let issue10 = seriesIssue(id: "10", title: "Saga 10", issueNumber: "10")
    let issue2 = seriesIssue(id: "2", title: "Saga 2", issueNumber: "2")
    let issue1 = seriesIssue(id: "1", title: "Saga 1", issueNumber: "1")
    #expect(
      buildVisibleLibraryItems(
        sourceItems: [issue10, issue2, issue1], filterState: LibraryFilterState(), searchQuery: "",
        sortMode: .LAST_READ, lastReadAtEpochMillisByItemId: [issue10.id: 9000, issue2.id: 5000],
        forceSeriesIssueOrder: false) == [issue10, issue2, issue1])
  }
  @Test("series search keeps relevance before canonical issue order")
  func searchRelevance() {
    let weak = seriesIssue(id: "2", title: "Saga 2", issueNumber: "2", tags: ["raw her"])
    let strong = seriesIssue(id: "10", title: "Raw Hero 10", issueNumber: "10")
    #expect(
      buildVisibleLibraryItems(
        sourceItems: [weak, strong], filterState: LibraryFilterState(), searchQuery: "raw her",
        sortMode: .TITLE, forceSeriesIssueOrder: true) == [strong, weak])
  }
  @Test("reading status filter limits visible items")
  func readingStatus() {
    let notStarted = seriesIssue(id: "1", title: "Saga 1")
    let inProgress = seriesIssue(id: "2", title: "Saga 2")
    let finished = seriesIssue(id: "3", title: "Saga 3")
    #expect(
      buildVisibleLibraryItems(
        sourceItems: [notStarted, inProgress, finished],
        filterState: LibraryFilterState(readingStatuses: [.IN_PROGRESS, .FINISHED]),
        searchQuery: "", sortMode: .TITLE,
        readingStatusByItemId: [
          notStarted.id: .NOT_STARTED, inProgress.id: .IN_PROGRESS, finished.id: .FINISHED,
        ]) == [inProgress, finished])
  }
}
private func seriesIssue(id: String, title: String, issueNumber: String? = nil, tags: [String] = [])
  -> ReadableItem
{
  ReadableItem(
    id: "kavita:item:\(id)", sourceType: .KAVITA, libraryId: "kavita:library:1", remoteId: id,
    remoteFileType: "series-1", title: title, format: .CBZ,
    comicMetadata: ComicMetadata(
      series: "Saga", issueTitle: title, issueNumber: issueNumber, tags: tags))
}
