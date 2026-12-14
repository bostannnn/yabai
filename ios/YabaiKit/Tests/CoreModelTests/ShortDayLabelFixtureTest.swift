import Foundation
import Testing
@testable import CoreModel

struct ShortDayLabelFixtureTest {
  @Test(.enabled(if: fixtureExists("ShortDayLabel")))
  func kotlinFixtures() throws {
    try runFixtures("ShortDayLabel", handlers: [
      "shortDayLabel(LocalDate,LocalDate)": { i in
        try (shortDayLabel(day: fixtureLocalDate(i.value("day")), today: fixtureLocalDate(i.value("today")), zone: .gmt)).fixtureJSON
      },
      "shortDayLabel(Long,Long,ZoneId)": { i in
        try (shortDayLabel(i.value("epochMillis"), i.value("nowEpochMillis"), fixtureZone(i))).fixtureJSON
      },
    ])
  }
}
