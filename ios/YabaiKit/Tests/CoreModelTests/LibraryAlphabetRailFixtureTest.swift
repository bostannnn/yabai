import Foundation
import Testing
@testable import CoreModel

struct LibraryAlphabetRailFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryAlphabetRail")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryAlphabetRail", handlers: [
      "assembleLibraryAlphabetSections": { i in
        try (assembleLibraryAlphabetSections(i.value("buckets"))).fixtureJSON
      },
    ])
  }
}
