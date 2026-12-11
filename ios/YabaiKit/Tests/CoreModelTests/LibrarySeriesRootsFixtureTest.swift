import Foundation
import Testing
@testable import CoreModel

struct LibrarySeriesRootsFixtureTest {
  @Test(.enabled(if: fixtureExists("LibrarySeriesRoots")))
  func kotlinFixtures() throws {
    try runFixtures("LibrarySeriesRoots", handlers: [
      "deriveSeriesGrouping": { i in
        try (deriveSeriesGrouping(sourceType: i.value("sourceType"), items: i.value("items"))).fixtureJSON
      },
      "deriveGridRootsWithMembers": { i in
        try (deriveGridRootsWithMembers(sourceType: i.value("sourceType"), sourceItems: i.value("sourceItems"))).fixtureJSON
      },
    ])
  }
}
