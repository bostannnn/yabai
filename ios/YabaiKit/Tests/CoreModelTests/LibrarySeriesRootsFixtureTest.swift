import Foundation
import Testing
@testable import CoreModel

struct LibrarySeriesRootsFixtureTest {
  @Test(.enabled(if: fixtureExists("LibrarySeriesRoots")))
  func kotlinFixtures() throws {
    try runFixtures("LibrarySeriesRoots", handlers: [
      "deriveKavitaSeriesGrouping": { i in
        try (deriveKavitaSeriesGrouping(i.value("items"))).fixtureJSON
      },
      "deriveStumpSeriesGrouping": { i in
        try (deriveStumpSeriesGrouping(i.value("items"))).fixtureJSON
      },
      "deriveGridRootsWithMembers": { i in
        try (deriveGridRootsWithMembers(sourceType: i.value("sourceType"), sourceItems: i.value("sourceItems"))).fixtureJSON
      },
    ])
  }
}
