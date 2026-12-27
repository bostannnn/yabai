import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryHeaderTest {
  @Test("series summary counts issues read and in progress") func test0() throws {
    let issues = [
      item(id: "1", format: FormatType.CBZ), item(id: "2", format: FormatType.CBZ),
      item(id: "3", format: FormatType.CBZ),
    ]
    let progress = ModelStringMap([("1", finished()), ("2", started(fraction: 0.4, lastRead: 10))])

    libraryAssertEqual(
      "3 issues · 1 read · 1 in progress",
      librarySeriesSummary(issues: issues, progressByItemId: progress))
    libraryAssertEqual(
      "3 issues · 1 read · 1 in progress · 1 of 3 on device",
      librarySeriesSummary(issues: issues, progressByItemId: progress, onDevice: ["2", "other"]))
  }

  @Test("next issue is the one being read, the most recent if several") func test1() throws {
    let issues = [
      item(id: "1", format: FormatType.CBZ), item(id: "2", format: FormatType.CBZ),
      item(id: "3", format: FormatType.CBZ),
    ]
    let progress = ModelStringMap([
      ("1", started(fraction: 0.2, lastRead: 5)), ("3", started(fraction: 0.5, lastRead: 9)),
    ])

    libraryAssertEqual(
      LibrarySeriesNext(item: issues[2], inProgress: true),
      librarySeriesNextIssue(issues: issues, progressByItemId: progress))
  }

  @Test("next issue follows the last finished one") func test2() throws {
    let issues = [
      item(id: "1", format: FormatType.CBZ), item(id: "2", format: FormatType.CBZ),
      item(id: "3", format: FormatType.CBZ),
    ]

    libraryAssertEqual(
      LibrarySeriesNext(item: issues[2], inProgress: false),
      librarySeriesNextIssue(
        issues: issues, progressByItemId: ModelStringMap([("1", finished()), ("2", finished())])))
    libraryAssertNil(librarySeriesNextIssue(issues: issues, progressByItemId: [:]))
    libraryAssertNil(librarySeriesNextIssue(
      issues: issues, progressByItemId: ["1": started(fraction: 0, lastRead: 10), "other": finished()]))
    libraryAssertNil(
      librarySeriesNextIssue(
        issues: issues, progressByItemId: ModelStringMap(issues.map { ($0.id, finished()) })))
  }

  @Test func phoneCountsIssuesOrVolumesWhilePaneNamesSeries() {
    let issues = librarySeriesKind(issues: [item(id: "1", format: .CBZ)])
    let volumes = librarySeriesKind(issues: [item(id: "v1", format: .CBZ)])
    let books = librarySeriesKind(issues: [item(id: "book", format: .EPUB)])
    #expect(issues.heading(title: "Series", beside: false, count: 1) == .init(title: "Issues", count: "1"))
    #expect(volumes.heading(title: "Series", beside: false, count: 1).title == "Volumes")
    #expect(books.heading(title: "Series", beside: false, count: 1).title == "Series")
    #expect(issues.heading(title: "Series", beside: true, count: 1).title == "Series")
    #expect(issues.heading(title: "Series", beside: false, count: nil).count == nil)
    #expect(issues.sortOptions(unreadFirst: true).map(\.label) == ["Unread first", "Issue order"])
    #expect(volumes.sortOptions(unreadFirst: false).filter(\.selected).map(\.label) == ["Volume order"])
    #expect(issues.sortOptions(unreadFirst: true).filter(\.selected).map(\.label) == ["Unread first"])
    #expect(LibrarySeriesOrder.UnreadFirst.mode == .LAST_READ && LibrarySeriesOrder.Number.mode == .SERIES)
  }

  @Test func seriesAndProgressCountsUseTheSameLocalThousandsSeparator() {
    let button = libraryInProgress(source: .KAVITA, filters: .init(), viewCounts: [.InProgress: 1001], onPile: 12)
    let heading = LibrarySeriesKind.Issues.heading(title: "Series", beside: true, count: 1474)
    #expect(heading.count == NumberFormatter.localizedString(from: 1474, number: .decimal))
    let count = NumberFormatter.localizedString(from: 1001, number: .decimal)
    #expect(button?.compact == count)
    #expect(button?.label == count + " in progress")
  }

  private func finished() -> ItemProgressSummary {
    return ItemProgressSummary(
      label: "Finished", fraction: 1, lastReadAtEpochMillis: 1, isFinished: true)
  }

  private func started(fraction: Float, lastRead: Int64) -> ItemProgressSummary {
    return ItemProgressSummary(label: "Resume", fraction: fraction, lastReadAtEpochMillis: lastRead)
  }

  private func item(id: String, format: FormatType, issueCount: Int? = nil) -> ReadableItem {
    return ReadableItem(
      id: id, sourceType: SourceType.KAVITA, libraryId: "library", title: "Item \(id)",
      format: format, issueCount: issueCount,
      comicMetadata: format == .CBZ ? ComicMetadata(series: "Series", issueNumber: id) : nil)
  }
}
