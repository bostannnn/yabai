import Foundation
import Testing
@testable import CoreModel

struct LibraryTagKindsFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryTagKinds")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryTagKinds", handlers: [
      "libraryTagGuess": { i in
        try (libraryTagGuess(i.value("tag"))).fixtureJSON
      },
      "libraryPlaceRegionGuess": { i in
        try (libraryPlaceRegionGuess(i.value("name"))).fixtureJSON
      },
      "libraryEraSlot": { i in
        try (libraryEraSlot(i.value("tag"))).fixtureJSON
      },
      "libraryEraPile": { i in
        try (libraryEraPile(i.value("label"))).fixtureJSON
      },
    ])
  }
}
