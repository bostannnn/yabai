import Foundation
import Testing

@testable import FeatureJournal

struct JournalOverviewModelTest {
  @Test func hourlyChartHitTestingIncludesEmptyHoursAndClampsAtTheEdges() {
    #expect(journalHourIndex(x: -1, width: 240, count: 24) == 0)
    #expect(journalHourIndex(x: 9.99, width: 240, count: 24) == 0)
    #expect(journalHourIndex(x: 10, width: 240, count: 24) == 1)
    #expect(journalHourIndex(x: 120, width: 240, count: 24) == 12)
    #expect(journalHourIndex(x: 240, width: 240, count: 24) == 23)
    #expect(journalHourIndex(x: 400, width: 240, count: 24) == 23)
    #expect(journalHourIndex(x: .nan, width: 240, count: 24) == nil)
    #expect(journalHourIndex(x: 100, width: 0, count: 24) == nil)
    #expect(journalHourIndex(x: 100, width: 240, count: 0) == nil)
  }

  @Test func hourlyScaleUsesOneUnitAcrossThePlot() {
    #expect(journalHourTicks(999).isEmpty)
    #expect(journalHourTicks(37_000) == ["37s", "18.5s", "0"])
    #expect(journalHourTicks(540_000) == ["9m", "4.5m", "0"])
    #expect(journalHourTicks(14_400_000) == ["4h", "2h", "0"])
  }

  @Test func overviewUsesSecondsForShortSessionsAndKeepsDetailPrecision() {
    #expect(journalOverviewDuration(0) == "0 sec")
    #expect(journalOverviewDuration(999) == "<1 sec")
    #expect(journalOverviewDuration(37_000) == "37 sec")
    #expect(journalOverviewDuration(60_000) == "1 min")
    #expect(journalOverviewDuration(7_200_000) == "2 h")
    #expect(journalOverviewDuration(13_263_000) == "3 h 41 min")
    #expect(exactJournalTime(13_263_000) == "3:41:03")
  }

  @Test("heat levels step by quarters of the busiest day") func test0() throws {
    for (v, m, want) in [(0, 25, 0), (2, 25, 1), (12, 25, 2), (18, 25, 3), (25, 25, 4), (3, 0, 1)] {
      #expect(journalHeatLevel(v, m) == want)
    }
  }
  @Test("a day weighs its minutes, and a day with reading but no time still shows") func test1()
    throws
  {
    #expect(jDay(5, pages: 900, events: 1, millis: 90_000).heatValue == 2)
    #expect(jDay(5, pages: 0, events: 1).heatValue == 1)
    #expect(jDay(5, pages: 0, events: 0).heatValue == 0)
  }
  @Test("the longest run counts consecutive days and keeps the first of a tie") func test2() throws
  {
    let run = try #require(longestReadingRun([17, 18, 21, 22, 23, 26, 27, 28].map { jDay($0) }))
    #expect(run.length == 3)
    #expect(run.first.dayOfMonth == 21)
    #expect(run.last.dayOfMonth == 23)
    #expect(run.rangeLabel() == "21–23 Oct")
  }
  @Test("a run crosses the end of a month") func test3() throws {
    let run = try #require(longestReadingRun([jDay(30, month: 9), jDay(1), jDay(2)]))
    #expect(run.length == 3)
    #expect(run.rangeLabel() == "30 Sep – 2 Oct")
  }
  @Test("a day label names the weekday") func test4() throws {
    #expect(jDay(17).longLabel(timeZone: journalTestZone) == "Saturday 17 October")
  }
  @Test("a day lists what was read then, finished books first") func test5() throws {
    let oct = jDate(10, 17, 20)
    let finished = jSummary(
      "finished",
      events: [
        jEvent(item: localBook("finished"), type: .FINISHED, fromPage: 10, page: 16, at: oct)
      ])
    let read = jSummary(
      "read",
      events: [
        jEvent(item: localBook("read"), type: .CONTINUED, fromPage: 1, page: 5, at: oct + 3_600_000)
      ], sessions: [minuteSession("read", oct + 3_000_000, 4)])
    let other = jSummary(
      "other", events: [jEvent(item: localBook("other"), type: .CONTINUED, at: oct + 86_400_000)])
    let entries = jOverview(finished: [finished], active: [read, other, finished]).dayEntries(
      jDay(17), timeZone: journalTestZone)
    #expect(entries.map { $0.summary.item.itemId } == ["finished", "read"])
    #expect(entries[0].line(timeZone: journalTestZone) == "Finished 20:00 · 6 pages")
    #expect(entries[1].line(timeZone: journalTestZone) == "Read 21:00 · 4 pages · 4 min")
    #expect(
      journalDaySummary(jDay(17, pages: 24, finished: 5), entries)
        == "24 pages · 5 finished · 4 min")
  }
  @Test func crossingMidnightReconcilesEachTitleWithCalendar() throws {
    let session = jSession(item: localBook("night"), start: jDate(10, 17, 23, 50), end: jDate(10, 18, 0, 5), from: 1, to: 11)
    let journal = jOverview(active: [jSummary("night", sessions: [session])])
    let first = try #require(journal.dayEntries(jDay(17), timeZone: journalTestZone).first)
    let second = try #require(journal.dayEntries(jDay(18), timeZone: journalTestZone).first)
    #expect(first.readingMillis == 600_000)
    #expect(second.readingMillis == 300_000)
    #expect(first.pages + second.pages == 10)
    #expect(first.window == JournalSessionWindow(start: "23:50", end: "24:00"))
    #expect(second.window == JournalSessionWindow(start: "00:00", end: "00:05"))
  }

  @Test("ratings group half stars toward the star below") func test6() throws {
    #expect([10, 9, 8, 1].map(journalRatingStarRow) == [5, 4, 4, 1])
    let summary = try #require(journalRatingSummary([10: 2, 9: 1, 7: 1]))
    #expect(summary.starCounts == [2, 1, 1, 0, 0])
    #expect(summary.count == 4)
    #expect(formatJournalAverage(summary.average) == "4.5")
    #expect(journalRatingSummary([:]) == nil)
    #expect(journalRatingSummary([8: 0]) == nil)
  }
  @Test("most read merges genres across books and comics and drops empty kinds") func test7() throws
  {
    let sections: [JournalFacetSection] = [
      .init(
        title: "Book genres", mediaType: .BOOK, facetType: .GENRE,
        rows: [.init(label: "Fantasy", itemIds: ["b1"]), .init(label: "Mystery", itemIds: ["b2"])]),
      .init(
        title: "Book authors", mediaType: .BOOK, facetType: .AUTHOR,
        rows: [.init(label: "Mira Kalden", itemIds: ["b1", "b2"])]),
      .init(
        title: "Comic genres", mediaType: .COMIC, facetType: .GENRE,
        rows: [.init(label: "Fantasy", itemIds: ["c1", "c2"])]),
      .init(title: "Comic tags", mediaType: .COMIC, facetType: .TAG, rows: []),
    ]
    let groups = journalMostReadGroups(
      sections, ["b1": .BOOK, "b2": .BOOK, "c1": .COMIC, "c2": .COMIC])
    #expect(groups.map(\.title) == ["Authors", "Genres"])
    #expect(groups[1].rows.map { $0.row.label } == ["Fantasy", "Mystery"])
    #expect(groups[1].rows[0].countLabel == "1 book, 2 comics")
    #expect(groups[1].rows[1].countLabel == "1 book")
    #expect(try jSingle(groups[0].rows).countLabel == "2 books")
  }
  @Test("a period with nothing in it is empty") func test8() throws {
    #expect(jOverview().isEmpty)
    #expect(!jOverview(days: [jDay(3)]).isEmpty)
  }
  @Test("year months go four across on a tablet and three on a phone") func test9() throws {
    #expect(journalYearMonthColumns(compact: false) == 4)
    #expect(journalYearMonthColumns(compact: true) == 3)
  }
}
