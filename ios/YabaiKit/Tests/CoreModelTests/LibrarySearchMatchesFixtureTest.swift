import Foundation
import Testing
@testable import CoreModel

struct LibrarySearchMatchesFixtureTest {
  @Test(.enabled(if: fixtureExists("LibrarySearchMatches")))
  func kotlinFixtures() throws {
    try runFixtures("LibrarySearchMatches", handlers: [
      "librarySearchSnippet": { i in
        try (librarySearchSnippet(i.value("item"), i.value("query"))).fixtureJSON
      },
      "librarySearchTagSuggestions": { i in
        try (librarySearchTagSuggestions(i.value("items"), i.value("query"), i.value("sorting"), limit: i.value("limit"))).fixtureJSON
      },
    ])
  }
}
