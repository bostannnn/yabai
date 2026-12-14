import Foundation
import Testing
@testable import CoreModel

struct PublishedYearFixtureTest {
  @Test(.enabled(if: fixtureExists("PublishedYear")))
  func kotlinFixtures() throws {
    try runFixtures("PublishedYear", handlers: [
      "publishedYearOf": { i in
        try (publishedYearOf(i.value("date"))).fixtureJSON
      },
      "isPlausiblePublishedYear": { i in
        try (isPlausiblePublishedYear(i.value("year"))).fixtureJSON
      },
    ])
  }
}
