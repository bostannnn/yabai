import Foundation
import Testing
@testable import CoreModel

struct LibraryPlaceCountriesFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryPlaceCountries")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryPlaceCountries", handlers: [
      "libraryPlaceCountry": { i in
        try (libraryPlaceCountry(i.value("name"))).fixtureJSON
      },
    ])
  }
}
