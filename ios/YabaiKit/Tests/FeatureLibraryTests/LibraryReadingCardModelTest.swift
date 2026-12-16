import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryReadingCardModelTest {
  @Test("on its own the card has one line, the author and the chapter or page") func test0() throws
  {
    libraryAssertEqual(
      ["Oona Fitch · Chapter 4 of 6"],
      libraryReadingCardLines(
        author: "Oona Fitch", progress: epub(chapterTitle: "The Ledger"), footnote: nil, tall: false
      ))
    libraryAssertEqual(
      ["Issue 2 · Page 5 of 8"],
      libraryReadingCardLines(author: "Issue 2", progress: comic(), footnote: nil, tall: false))
    libraryAssertEqual(
      ["Page 5 of 8"],
      libraryReadingCardLines(author: nil, progress: comic(), footnote: nil, tall: false))
    libraryAssertEqual(
      ["Oona Fitch"],
      libraryReadingCardLines(
        author: "Oona Fitch", progress: ItemProgressSummary(label: "Resume at 40%", fraction: 0.4),
        footnote: nil, tall: false))
    libraryAssertEqual(
      [String](), libraryReadingCardLines(author: nil, progress: nil, footnote: nil, tall: false))
  }

  @Test(
    "beside the shelves the author and the place get a line each, the place with the chapter's name"
  ) func test1() throws {
    libraryAssertEqual(
      ["Oona Fitch", "Chapter 4 of 6 · The Lighthouse Ledger"],
      libraryReadingCardLines(
        author: "Oona Fitch", progress: epub(chapterTitle: "The Lighthouse Ledger"), footnote: nil,
        tall: true))
    libraryAssertEqual(
      ["Oona Fitch", "Chapter 4 of 6"],
      libraryReadingCardLines(
        author: "Oona Fitch", progress: epub(chapterTitle: nil), footnote: nil, tall: true))
    libraryAssertEqual(
      ["Page 5 of 8"],
      libraryReadingCardLines(author: nil, progress: comic(), footnote: nil, tall: true))
  }

  @Test("a reading order's footnote takes the place's spot") func test2() throws {
    let then = "Then Neon Ronin #13, The Long Eclipse #3"
    libraryAssertEqual(
      ["Issue 12 · \(then)"],
      libraryReadingCardLines(author: "Issue 12", progress: comic(), footnote: then, tall: false))
    libraryAssertEqual(
      ["Issue 12", then],
      libraryReadingCardLines(author: "Issue 12", progress: comic(), footnote: then, tall: true))
  }

  @Test("a repeated chapter label is removed only for the current chapter")
  func chapterPrefix() {
    for (title, name) in [("Chapter 4 · Ledger", "Ledger"), ("Chapter 40 · Ledger", "Chapter 40 · Ledger")] {
      libraryAssertEqual(
        ["Chapter 4 of 6 · \(name)"],
        libraryReadingCardLines(
          author: nil, progress: epub(chapterTitle: title), footnote: nil, tall: true))
    }
  }

  @Test("a chapter name that only numbers the chapter is left out") func test3() throws {
    ["Chapter 4", "chapter 4.", "Part II", "IV", "4", "Глава 4"].forEach { (title: String) in
      libraryAssertEqual(
        ["Chapter 4 of 6"],
        libraryReadingCardLines(
          author: nil, progress: epub(chapterTitle: title), footnote: nil, tall: true))
    }
    ["Chapter 4: The Ledger", "Civil Dawn", "Mix"].forEach { (title: String) in
      libraryAssertEqual(
        ["Chapter 4 of 6 · \(title)"],
        libraryReadingCardLines(
          author: nil, progress: epub(chapterTitle: title), footnote: nil, tall: true))
    }
  }

  @Test("the bar's label is the percentage, with the time left when the pace is known") func test4()
    throws
  {
    libraryAssertEqual(
      "47% · 25 min left",
      try libraryReadingCardBarLabel(progress: epub(chapterTitle: nil), timeLeftMillis: 25 * Minute)
    )
    libraryAssertEqual(
      "63%", try libraryReadingCardBarLabel(progress: comic(), timeLeftMillis: nil))
    libraryAssertEqual(
      "Not started", try libraryReadingCardBarLabel(progress: nil, timeLeftMillis: 25 * Minute))
  }

  @Test("time left reads in minutes, then hours and minutes, then whole hours") func test5() throws
  {
    libraryAssertEqual("Under a minute left", libraryReadingTimeLeftLabel(20_000))
    libraryAssertEqual("25 min left", libraryReadingTimeLeftLabel(25 * Minute + 10_000))
    libraryAssertEqual("1 h 20 min left", libraryReadingTimeLeftLabel(80 * Minute))
    libraryAssertEqual("2 h left", libraryReadingTimeLeftLabel(120 * Minute))
    libraryAssertEqual("13 h left", libraryReadingTimeLeftLabel(12 * 60 * Minute + 40 * Minute))
  }

  @Test("the bar breaks at the chapters, else at a short comic's pages") func test6() throws {
    libraryAssertEqual(
      [0, 0.1, 0.24, 0.38, 1],
      libraryReadingCardSegments(epub(chapterTitle: nil, starts: [0, 0.1, 0.24, 0.38])))
    // A first chapter after a foreword still starts a piece; the foreword is the piece before $0.
    libraryAssertEqual(
      [0, 0.05, 0.5, 1], libraryReadingCardSegments(epub(chapterTitle: nil, starts: [0.05, 0.5])))
    libraryAssertEqual([0, 0.25, 0.5, 0.75, 1], libraryReadingCardSegments(comic(pages: 4)))
  }

  @Test("the bar is whole without breaks or with too many") func test7() throws {
    libraryAssertNil(libraryReadingCardSegments(epub(chapterTitle: nil, starts: [])))
    libraryAssertNil(libraryReadingCardSegments(comic(pages: 200)))
    libraryAssertNil(
      libraryReadingCardSegments(epub(chapterTitle: nil, starts: (0..<40).map { Float($0) / 40 })))
    libraryAssertNil(libraryReadingCardSegments(nil))
  }

  @Test("the overline's day is today, yesterday, days ago, then the date") func test8() throws {
    let zone = TimeZone.gmt
    let now: Int64 = 1_761_400_000_000
    libraryAssertEqual(
      LibraryReadDay("today"),
      libraryLastReadDay(lastReadAtEpochMillis: now - Minute, nowMillis: now, zone: zone))
    libraryAssertEqual(
      LibraryReadDay("yesterday"),
      libraryLastReadDay(lastReadAtEpochMillis: now - Day, nowMillis: now, zone: zone))
    libraryAssertEqual(
      LibraryReadDay("3 days ago"),
      libraryLastReadDay(lastReadAtEpochMillis: now - 3 * Day, nowMillis: now, zone: zone))
    libraryAssertEqual(
      true,
      libraryLastReadDay(lastReadAtEpochMillis: now - 30 * Day, nowMillis: now, zone: zone)?.isDate)
    libraryAssertNil(libraryLastReadDay(lastReadAtEpochMillis: 0, nowMillis: now, zone: zone))
  }

  private func epub(chapterTitle: String?, starts: [Float] = []) -> ItemProgressSummary {
    return ItemProgressSummary(
      label: "Resume", fraction: 0.47, currentPage: 47, pageCount: 73, chapter: 4, chapterCount: 6,
      chapterTitle: chapterTitle, chapterStarts: starts)
  }

  private func comic(pages: Int = 8) -> ItemProgressSummary {
    return ItemProgressSummary(
      label: "Resume on page 5 of \(pages)", fraction: Float(5) / Float(pages), currentPage: 5,
      pageCount: pages)
  }

  private let Minute: Int64 = 60_000
  private var Day: Int64 { 24 * 60 * Minute }
}
