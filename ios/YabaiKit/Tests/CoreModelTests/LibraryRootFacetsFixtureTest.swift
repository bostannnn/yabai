import Foundation
import Testing
@testable import CoreModel

struct LibraryRootFacetsFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryRootFacets")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryRootFacets", handlers: [
      "ReadableItem.libraryRootFacetEntries": { i in
        try ((i.value("item", ReadableItem.self)).libraryRootFacetEntries()).fixtureJSON
      },
    ])
  }
}
