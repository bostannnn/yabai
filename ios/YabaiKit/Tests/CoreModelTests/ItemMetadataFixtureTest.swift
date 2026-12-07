import Foundation
import Testing
@testable import CoreModel

struct ItemMetadataFixtureTest {
  @Test(.enabled(if: fixtureExists("ItemMetadata")))
  func kotlinFixtures() throws {
    try runFixtures("ItemMetadata", handlers: [
      "BookMetadata.primaryAuthor": { i in
        try ((i.value("metadata", BookMetadata.self)).primaryAuthor()).fixtureJSON
      },
      "BookMetadata.normalizedAuthors": { i in
        try ((i.value("metadata", BookMetadata.self)).normalizedAuthors()).fixtureJSON
      },
      "ReadableItem.facetMetadata": { i in
        try ((i.value("item", ReadableItem.self)).facetMetadata()).fixtureJSON
      },
      "Iterable.aggregateFacetMetadata": { i in
        try ((i.value("items", [ReadableItem].self)).aggregateFacetMetadata()).fixtureJSON
      },
    ])
  }
}
