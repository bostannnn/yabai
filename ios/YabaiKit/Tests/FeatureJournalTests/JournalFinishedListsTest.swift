import Foundation
import Testing

@testable import FeatureJournal

struct JournalFinishedListsTest {
  @Test func selectionFollowsLiveCountsAndDisappearsWithRecord() {
    var a = finishedList(), b = finishedList()
    b.id = "list:b"
    a.bookCount = 8
    let selected = a.id
    #expect([a, b].selectedList(selected)?.bookCount == 8)
    a.bookCount = 9
    #expect([b, a].selectedList(selected)?.bookCount == 9)
    #expect([b].selectedList(selected) == nil)
  }
  @Test("the dates say when it was started and finished") func test0() throws {
    let list = finishedList()
    #expect(
      list.datesLine(jDate(10, 30, 1), zone: journalTestZone) == "Started 19 Oct · finished today")
    #expect(
      list.datesLine(jDate(10, 31, 1), zone: journalTestZone)
        == "Started 19 Oct · finished yesterday")
    var same = list
    same.startedAtEpochMillis = jDate(10, 30, 1)
    #expect(same.datesLine(jDate(11, 5, 1), zone: journalTestZone) == "Finished 30 Oct")
    #expect(list.days(zone: journalTestZone) == 12)
  }
  @Test func figureTimeUsesTheJournalMinuteThreshold() {
    var list = finishedList()
    list.readMillis = 59_999
    #expect(list.figures(zone: journalTestZone).first(where: { $0.1 == "read" })?.0 == "–")
    list.readMillis = 60_000
    #expect(list.figures(zone: journalTestZone).first(where: { $0.1 == "read" })?.0 == "1 min")
  }
  @Test("the figures count books, series, time read and days") func test1() throws {
    let list = finishedList()
    #expect(list.figuresLine() == "14 books · 4 series · 9 h 20 min read")
    let figures = list.figures(zone: journalTestZone)
    #expect(figures.prefix(3).map { $0.0 } == ["14", "4", "9 h 20 min"])
    #expect(figures.prefix(3).map { $0.1 } == ["books", "series", "read"])
  }
}
private func finishedList() -> JournalFinishedList {
  JournalFinishedList(
    id: "list:a", name: "The Long Eclipse", startedAtEpochMillis: jDate(10, 19, 1),
    finishedAtEpochMillis: jDate(10, 30, 1), bookCount: 14, seriesCount: 4,
    readMillis: 560 * 60_000, books: [])
}
