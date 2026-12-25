import Foundation
import Testing
@testable import FeatureJournal

struct JournalBreakdownTest {
  @Test func hourlyScaleUsesOneUnitAcrossThePlot() {
    #expect(journalHourScale(999).ticks.isEmpty)
    #expect(journalHourScale(37_000).ticks == ["1m", "30s", "0"])
    #expect(journalHourScale(540_000).ticks == ["10m", "5m", "0"])
    #expect(journalHourScale(13_263_000).ticks == ["4h", "2h", "0"])
    #expect(journalHourScale(150 * 3_600_000).ticks == ["200h", "100h", "0"])
    #expect(journalHourScale(14_400_000).ticks == ["4h", "2h", "0"])
  }

  @Test func overviewUsesSecondsForShortSessions() {
    #expect(journalOverviewDuration(0) == "0 sec")
    #expect(journalOverviewDuration(999) == "<1 sec")
    #expect(journalOverviewDuration(37_000) == "37 sec")
    #expect(journalOverviewDuration(60_000) == "1 min")
    #expect(journalOverviewDuration(7_200_000) == "2 h")
    #expect(journalOverviewDuration(13_263_000) == "3 h 41 min")
  }

  @Test func scaleHoldsEveryPeak() {
    for minutes in Int64(1)...12_000 {
      let peak = minutes * 60_000
      let top = journalHourScale(peak).top
      #expect(top >= peak && top <= peak * 3)
    }
  }

  @Test func fingerPicksHourUnderIt() {
    for (x, expected) in [(-20, 0), (9, 0), (125, 12), (900, 23)] {
      #expect(journalHourIndex(x: CGFloat(x), width: 240, count: 24) == expected)
    }
    #expect(journalHourIndex(x: 10, width: 0, count: 24) == nil)
  }

  @Test func durationAndRelativeBarsKeepOriginalYearAndMonth() {
    var opened = -1
    let data = timeBreakdown([
      JournalTimeBucket(key: 7, label: "Aug", totalMillis: 0, averageMillis: 0),
      JournalTimeBucket(key: 8, label: "Sep", totalMillis: 1_800_000, averageMillis: 0),
      JournalTimeBucket(key: 9, label: "Oct", totalMillis: 3_600_000, averageMillis: 0),
    ], year: "2026") { opened = $0 }
    #expect(data.total == "1 h 30 min")
    #expect(data.periodTitle == "2026")
    #expect(data.format(0) == "0 sec")
    #expect(data.fraction(data.rows[1]) == 0.5)
    #expect(data.listed.map(\.label) == ["September", "October"])
    #expect(data.rows[0].open == nil)
    data.rows[2].open?()
    #expect(opened == 9)
  }

  @Test func zeroAndLargePageCountsKeepTheirUnitsAndPrecision() {
    let empty = JournalValue(label: "Monday", amount: 0)
    let data = JournalBreakdown([empty], pages: true)
    #expect(data.fraction(empty) == 0)
    #expect(data.format(1) == "1 page")
    #expect(data.format(12345) == "12,345 pages")
    #expect(data.listed.isEmpty)
  }
}
