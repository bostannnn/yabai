import Foundation
import Testing
@testable import CoreModel

struct LibraryFilterFacetCountsFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryFilterFacetCounts")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryFilterFacetCounts", handlers: [
      "LibraryFilterFacetCounts.isEmpty": { i in
        try ((i.value("counts", LibraryFilterFacetCounts.self)).isEmpty).fixtureJSON
      },
      "LibraryFilterFacetCounts.countOf": { i in
        try ((i.value("counts", LibraryFilterFacetCounts.self)).countOf(i.value("panel"), i.value("value"))).fixtureJSON
      },
    ])
  }
}
