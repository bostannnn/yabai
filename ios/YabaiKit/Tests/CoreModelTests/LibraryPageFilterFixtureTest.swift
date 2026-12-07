import Foundation
import Testing
@testable import CoreModel

struct LibraryPageFilterFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryPageFilter")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryPageFilter", handlers: [
      "libraryPageBarIndex": { i in
        try (libraryPageBarIndex(i.value("pageCount"))).fixtureJSON
      },
      "LibraryPageRange.contains": { i in
        try ((i.value("range", LibraryPageRange.self)).contains(i.value("pageCount"))).fixtureJSON
      },
      "LibraryPageRange.matches": { i in
        try ((i.value("range", LibraryPageRange.self)).matches(i.value("pageCount"))).fixtureJSON
      },
      "ReadableItem.libraryPageCount": { i in
        try ((i.value("item", ReadableItem.self)).libraryPageCount()).fixtureJSON
      },
      "buildLibraryPageHistogram": { i in
        let counts = try i.value("pageCountById", ModelStringMap<Int?>.self)
        return try buildLibraryPageHistogram(i.value("items"), pageCountOf: { counts[$0.id] ?? nil }).fixtureJSON
      },
      "LibraryPageHistogram.hasKnownLengths": { i in
        try ((i.value("histogram", LibraryPageHistogram.self)).hasKnownLengths).fixtureJSON
      },
      "LibraryPageStops": { i in
        LibraryPageStops.fixtureJSON
      },
    ])
  }
}
