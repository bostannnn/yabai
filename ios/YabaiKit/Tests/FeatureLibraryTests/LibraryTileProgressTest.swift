import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryTileProgressTest {

  @Test("a book opened on its first screen is just started, with no bar") func test0() throws {
    let progress = ItemProgressSummary(
      label: "Resume from saved location", fraction: 0, currentPage: 1, pageCount: 73)

    #expect(progress.isJustStarted)
    libraryAssertEqual("Just started", try progress.tileLabel)
    libraryAssertNil(try progress.tileBarFraction)
  }

  @Test("under one percent is just started") func test1() throws {
    let progress = ItemProgressSummary(label: "Resume at 1%", fraction: 0.006)

    libraryAssertEqual("Just started", try progress.tileLabel)
    libraryAssertNil(try progress.tileBarFraction)
  }

  @Test("a comic on its first page is just started although the page counts as read") func test2()
    throws
  {
    let progress = ItemProgressSummary(
      label: "Resume on page 1 of 8", fraction: 0.125, currentPage: 1, pageCount: 8)

    #expect(progress.isJustStarted)
    libraryAssertEqual("Just started", try progress.tileLabel)
    libraryAssertNil(try progress.tileBarFraction)
  }

  @Test("from the second page a tile says the rounded percentage, without the page") func test3()
    throws
  {
    let progress = ItemProgressSummary(
      label: "Resume on page 2 of 8", fraction: 0.25, currentPage: 2, pageCount: 8)

    #expect(!(progress.isJustStarted))
    libraryAssertEqual("25%", try progress.tileLabel)
    libraryAssertEqual(0.25, try progress.tileBarFraction)
    libraryAssertEqual(
      "96%",
      try ItemProgressSummary(label: "", fraction: 0.96, currentPage: 71, pageCount: 73).tileLabel)
  }

  @Test("a finished book says nothing on its tile") func test4() throws {
    let finished = ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
    let lastPage = ItemProgressSummary(
      label: "Resume on page 1 of 1", fraction: 1, currentPage: 1, pageCount: 1)

    libraryAssertNil(try finished.tileLabel)
    libraryAssertNil(try finished.tileBarFraction)
    #expect(!(finished.isJustStarted))
    libraryAssertNil(try lastPage.tileLabel)
    #expect(!(lastPage.isJustStarted))
  }

  @Test("a series counts only issues read into as in progress") func test5() throws {
    let issues = (1...3).map { number in issue(number: number) }
    let progress = ModelStringMap([
      (issues[0].id, ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)),
      (issues[1].id, ItemProgressSummary(label: "", fraction: 0.5, currentPage: 4, pageCount: 8)),
      (issues[2].id, ItemProgressSummary(label: "", fraction: 0.125, currentPage: 1, pageCount: 8)),
    ])

    libraryAssertEqual(
      "3 issues · 1 read · 1 in progress",
      librarySeriesSummary(issues: issues, progressByItemId: progress))
  }
}

private func issue(number: Int) -> ReadableItem {
  return ReadableItem(
    id: "local:issue-\(number)", sourceType: SourceType.LOCAL, libraryId: "local:library",
    title: "Star Courier \(number)", format: FormatType.CBZ,
    comicMetadata: ComicMetadata(series: "Star Courier", issueNumber: number.description))
}
