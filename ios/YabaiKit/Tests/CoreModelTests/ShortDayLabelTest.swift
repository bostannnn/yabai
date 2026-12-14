import Foundation
import Testing

@testable import CoreModel

struct ShortDayLabelTest {

  private var today: Date { date(2026, 11, 6) }
  private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar.date(from: DateComponents(year: year, month: month, day: day))!
  }

  @Test("leavesOutThisYear")
  func leavesOutThisYear() throws {
    #expect(shortDayLabel(day: date(2026, 11, 3), today: today) == "3 Nov")
    #expect(shortDayLabel(day: date(2026, 1, 1), today: today) == "1 Jan")
  }
  @Test("writesAnotherYear")
  func writesAnotherYear() throws {
    #expect(shortDayLabel(day: date(2025, 12, 31), today: today) == "31 Dec 2025")
    #expect(shortDayLabel(day: date(2027, 11, 3), today: today) == "3 Nov 2027")
  }
  @Test("readsAMomentInTheGivenZone")
  func readsAMomentInTheGivenZone() throws {
    let late: Int64 = 1_793_750_400_000 - 1
    let now: Int64 = 1_793_923_200_000
    #expect(shortDayLabel(late, now, .gmt) == "3 Nov")
    #expect(
      shortDayLabel(late, now, try #require(TimeZone(identifier: "Europe/Moscow"))) == "4 Nov")
  }
}
