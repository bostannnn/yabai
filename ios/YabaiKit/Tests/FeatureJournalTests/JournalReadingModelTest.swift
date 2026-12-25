import Foundation
import Testing

@testable import FeatureJournal

struct JournalReadingModelTest {
  @Test("what you read puts the longest first and folds the ones only opened") func test0() throws {
    let kristina = jSummary(
      "kristina",
      sessions: [
        minuteSession("kristina", jDate(10, 20, 23), 22),
        minuteSession("kristina", jDate(10, 21, 23), 10),
        minuteSession("kristina", jDate(10, 22, 1), 49),
      ])
    let lily = jSummary("lily", sessions: [minuteSession("lily", jDate(10, 19, 2), 64)])
    let finished = jSummary(
      "finished",
      events: [
        jEvent(
          item: localBook("finished"), type: .FINISHED, fromPage: 1, page: 38, at: jDate(10, 24, 1))
      ], sessions: [minuteSession("finished", jDate(10, 24, 1), 11)])
    let elsewhere = jSummary(
      "elsewhere",
      events: [
        jEvent(
          item: localBook("elsewhere"), type: .CONTINUED, fromPage: 10, page: 30,
          at: jDate(10, 18, 9))
      ])
    let glanced = jSummary("glanced", sessions: [minuteSession("glanced", jDate(10, 17, 22), 1)])
    let opened = jSummary(
      "opened", events: [jEvent(item: localBook("opened"), page: 5, at: jDate(10, 18, 1))])
    let reading = jOverview(
      finished: [finished], active: [glanced, opened, elsewhere, finished, lily, kristina]
    ).whatYouRead(timeZone: journalTestZone)
    #expect(
      reading.read.map { $0.summary.item.itemId } == ["kristina", "lily", "finished", "elsewhere"])
    #expect(reading.opened.map { $0.summary.item.itemId } == ["glanced", "opened"])
    #expect(reading.read[0].readingMillis == 81 * 60_000)
    #expect(reading.read[0].readingDays == 3)
    #expect(reading.read[2].needsRating)
    #expect(!reading.read[0].needsRating)
    #expect(reading.read[3].pages == 20)
  }
  @Test("the days you read name the run that reaches today") func test1() throws {
    let now = jDate(10, 25, 18)
    let running = jOverview(days: (17...25).map { jDay($0, millis: 600_000) }).summary(
      now, timeZone: journalTestZone)
    #expect(running.readingDays == 9)
    #expect(running.daysSoFar == 25)
    #expect(running.daysLine(.MONTH, timeZone: journalTestZone) == "Every day since 17 Oct")
    let yesterday = jOverview(days: (20...24).map { jDay($0, millis: 600_000) }).summary(
      now, timeZone: journalTestZone)
    #expect(yesterday.daysLine(.MONTH, timeZone: journalTestZone) == "Every day since 20 Oct")
    let broken = jOverview(days: [3, 4, 5, 6, 20].map { jDay($0) }).summary(
      now, timeZone: journalTestZone)
    #expect(broken.currentRun == nil)
    #expect(broken.daysLine(.MONTH) == "Longest run 4 days, 3–6 Oct")
    #expect(
      jOverview(days: [jDay(3), jDay(20)]).summary(now, timeZone: journalTestZone).daysLine(.MONTH)
        == "Of 25 so far")
    #expect(
      jOverview(days: [jDay(3), jDay(20)]).summary(jDate(11, 2, 9), timeZone: journalTestZone)
        .daysLine(.MONTH) == "Of 31")
  }
  @Test("the year's longest run is named by its dates, not the month it ends in") func test2()
    throws
  {
    let days = (13...30).map { jDay($0, month: 4) } + (1...3).map { jDay($0, month: 5) }
    let summary = jOverview(period: .YEAR, days: days).summary(
      jDate(10, 25, 9), timeZone: journalTestZone)
    #expect(summary.longestRun?.length == 21)
    #expect(summary.longestRun?.rangeLabel() == "13 Apr – 3 May")
    #expect(summary.daysLine(.YEAR) == "Longest run 21 days, 13 Apr – 3 May")
    #expect(
      jOverview(period: .YEAR, days: [jDay(3), jDay(20)]).summary(
        jDate(10, 25, 9), timeZone: journalTestZone
      ).daysLine(.YEAR) == "Of 298 so far this year")
  }
  @Test func ratingBrowserDeduplicatesTitlesAndKeepsWaitingSeparate() throws {
    var high = jSummary("C"), half = jSummary("A")
    high.entry = jEntry(localBook("C"), rating: 10, at: 0)
    half.entry = jEntry(localBook("A"), rating: 9, at: 0)
    let waiting = jSummary("B")
    let journal = jOverview(finished: [waiting, half], active: [high, half])
    let reading = journal.whatYouRead(timeZone: journalTestZone)
    #expect(journal.browserTitles(reading: reading, waitingOnly: nil).map(\.summary) == [high, half])
    #expect(journal.browserTitles(reading: reading, waitingOnly: false).map(\.summary) == [waiting, half])
    #expect(journal.browserTitles(reading: reading, waitingOnly: true).map(\.summary) == [waiting])
  }

  @Test func paceIsOnlySaidOfMoreThanOneDay() {
    func pace(through last: Int) -> String? {
      var model = jOverview(days: (20...last).map { jDay($0, millis: 1_800_000) })
      model.stats.readingTimeMillis = Int64(last - 19) * 1_800_000
      return model.summary(jDate(10, 25, 9), timeZone: journalTestZone).paceLine()
    }
    #expect(pace(through: 20) == nil)
    #expect(pace(through: 21) == "About 30 min on a day you read")
  }

  @Test func adjustingAwayAndBackAnnouncesPeakOnlyAtPeak() throws {
    let buckets = hours(Dictionary(uniqueKeysWithValues: (0..<24).map { ($0, $0 == 11 ? 12 : 10) }))
    #expect(journalReadingHoursLabel(buckets) == "Spread across the day")
    let peak = try #require(buckets.max { $0.totalMillis < $1.totalMillis })
    let next = try #require(peak.adjustedHour(.increment, in: buckets))
    #expect(next.spokenHour(peak: peak.key) == "12:00–13:00, 10 min")
    let back = try #require(next.adjustedHour(.decrement, in: buckets))
    #expect(back.spokenHour(peak: peak.key) == "Peak · 11:00–12:00, 12 min")
  }

  @Test func lastBarUsesPeriodAndLocalDate() {
      let month = jOverview()
      #expect(month.lastBar(jDate(9, 30, 9), timeZone: journalTestZone) == -1)
      #expect(month.lastBar(jDate(10, 25, 9), timeZone: journalTestZone) == 24)
      #expect(month.lastBar(jDate(12, 2, 9), timeZone: journalTestZone) == 30)
      #expect(jOverview(period: .YEAR).lastBar(jDate(10, 25, 9), timeZone: journalTestZone) == 9)
      #expect(jOverview(period: .YEAR).lastBar(jDate(2, 1, 9, year: 2027), timeZone: journalTestZone) == 11)
  }

  @Test func ratingsCountHalfStarsAndKeepWhatWaitsApart() throws {
    let empty = jOverview()
    #expect(empty.ratings(reading: empty.whatYouRead()) == nil)
    var high = jSummary("A"), half = jSummary("B")
    high.entry = jEntry(localBook("A"), rating: 10, at: 0)
    half.entry = jEntry(localBook("B"), rating: 9, at: 0)
    let waiting = jSummary("C")
    let journal = jOverview(finished: [high, waiting], active: [high, half])
    let model = try #require(journal.ratings(reading: journal.whatYouRead()))
    #expect(model.average == 4.75)
    #expect(model.spokenCounts == "Average 4.8. 4.5 stars: 1, 5 stars: 1")
    #expect(model.waiting == [waiting])
    #expect(model.only == nil)
    #expect(model.halves == [0, 0, 0, 0, 0, 0, 0, 0, 1, 1])
    let single = jOverview(finished: [high])
    #expect(single.ratings(reading: single.whatYouRead())?.only == high)
    #expect(single.ratings(reading: single.whatYouRead())?.waiting.isEmpty == true)
    let unrated = jOverview(finished: [waiting])
    let none = try #require(unrated.ratings(reading: unrated.whatYouRead()))
    #expect(none.count == 0)
    #expect(none.average == 0)
    #expect(none.waiting == [waiting])
  }
  @Test("reading hours find the stretch that holds most of the time") func test4() throws {
    let october = hours([
      0: 100, 1: 43, 8: 5, 11: 5, 12: 5, 13: 5, 15: 5, 17: 14, 20: 5, 21: 5, 22: 5, 23: 21,
    ])
    #expect(journalReadingHours(october)?.0 == 0)
    #expect(journalReadingHours(october)?.1 == 2)
    #expect(journalReadingHoursLabel(october) == "Mostly 00:00–02:00")
    #expect(
      journalReadingHoursLabel(hours([22: 30, 23: 40, 0: 30, 12: 20])) == "Mostly 22:00–01:00")
    #expect(journalReadingHoursLabel(hours([15: 100, 9: 5])) == "Mostly around 15:00")
    #expect(
      journalReadingHoursLabel(hours(Dictionary(uniqueKeysWithValues: (0..<24).map { ($0, 10) })))
        == "Spread across the day")
    #expect(journalReadingHours(hours([:])) == nil)
  }
  @Test("times read short in a square and in the summary") func test5() throws {
    #expect(formatJournalCellMinutes(20_000) == "1m")
    #expect(formatJournalCellMinutes(22 * 60_000) == "22m")
    #expect(formatJournalCellMinutes(87 * 60_000) == "1h 27")
    #expect(formatJournalCellMinutes(65 * 60_000) == "1h 05")
    #expect(formatJournalCellMinutes(120 * 60_000) == "2h")
    #expect(formatJournalCellMinutes(614 * 60_000) == "10h")
    #expect(formatJournalReadingTime(204 * 60_000) == "3 h 24 min")
    #expect(formatJournalReadingTime(61 * 3_600_000 + 12 * 60_000) == "61 h")
  }
  @Test("most read shows from two finished books and compares only counts that differ") func test6()
    throws
  {
    #expect(!jOverview().showsMostRead)
    #expect(!jOverview(finished: [jSummary("a")]).showsMostRead)
    #expect(jOverview(finished: [jSummary("a"), jSummary("b")]).showsMostRead)
    let section = JournalFacetSection(
      title: "Authors", mediaType: .BOOK, facetType: .AUTHOR, rows: [])
    let equal = JournalMostReadGroup(
      title: "Authors", section: section,
      rows: [mostRead("Tartt", ["b1"]), mostRead("Rooney", ["b2"])])
    let differing = JournalMostReadGroup(
      title: "Writers", section: section,
      rows: [mostRead("Moore", ["c1", "c2"]), mostRead("Tynion", ["c3"])])
    #expect(!equal.barsCompare)
    #expect(differing.barsCompare)
  }
  @Test("pages split where both kinds were read and books load after events") func test7() throws {
    var overview = jOverview()
    overview.stats = JournalStats(
      booksFinished: 1, comicsFinished: 2, pagesRead: 1441, bookPagesRead: 1403, comicPagesRead: 38)
    let loading = overview.summary(jDate(10, 25, 9), timeZone: journalTestZone)
    #expect(formatJournalCount(loading.pages) == "1,441")
    #expect(loading.pagesLine() == "Books 1,403 · comics 38")
    #expect(formatJournalCount(16_200) == "16.2K")
    #expect(JournalSnapshot(events: [jEvent(at: jDate(10, 25, 9))]).booksLoading)
    #expect(!JournalSnapshot().booksLoading)
    #expect(
      !JournalSnapshot(events: [jEvent(at: jDate(10, 25, 9))], itemSummaries: [jSummary("a")])
        .booksLoading)
  }
  @Test("pages go by day in a month and by month in a year") func test8() throws {
    let month = jOverview(days: [jDay(19, pages: 133), jDay(20, pages: 20)]).pagesBars(
      timeZone: journalTestZone)
    #expect(month.count == 31)
    #expect(month[18].pages == 133)
    #expect(month[18].name == "Mon 19 Oct")
    #expect(month[0].label == "1")
    let year = jOverview(period: .YEAR, days: [jDay(19, pages: 133), jDay(3, month: 4, pages: 7)])
      .pagesBars(timeZone: journalTestZone)
    #expect(year.count == 12)
    #expect(year[9].pages == 133)
    #expect(year[3].name == "April")
  }
  @Test("the busiest month is the one with the most time") func test9() throws {
    let year = (0..<12).map {
      JournalTimeBucket(
        key: $0, label: shortMonthName($0), totalMillis: $0 == 5 ? 99 : Int64($0), averageMillis: 0)
    }
    #expect(journalBusiestMonth(year) == 5)
    #expect(journalBusiestMonth(year.map { $0.copy { $0.totalMillis = 0 } }) == nil)
  }
}
private func hours(_ minutes: [Int: Int]) -> [JournalTimeBucket] {
  (0..<24).map {
    let total = Int64(minutes[$0] ?? 0) * 60_000
    return JournalTimeBucket(
      key: $0, label: String(format: "%02d", $0), totalMillis: total, averageMillis: total / 31)
  }
}
private func mostRead(_ label: String, _ ids: [String]) -> JournalMostReadRow {
  JournalMostReadRow(row: JournalFacetRow(label: label, itemIds: ids), books: ids.count, comics: 0)
}
