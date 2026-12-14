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
    libraryAssertEqual(
      LibrarySeriesNext(item: issues[0], inProgress: false),
      librarySeriesNextIssue(issues: issues, progressByItemId: [:]))
    libraryAssertNil(
      librarySeriesNextIssue(
        issues: issues, progressByItemId: ModelStringMap(issues.map { ($0.id, finished()) })))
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
