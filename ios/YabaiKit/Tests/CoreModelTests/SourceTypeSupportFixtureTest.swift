import Foundation
import Testing
@testable import CoreModel

struct SourceTypeSupportFixtureTest {
  @Test(.enabled(if: fixtureExists("SourceTypeSupport")))
  func kotlinFixtures() throws {
    try runFixtures("SourceTypeSupport", handlers: [
      "SourceType.displayName": { i in
        try ((i.value("sourceType", SourceType.self)).displayName()).fixtureJSON
      },
      "ReadableItem.printedPageCount": { i in
        try ((i.value("item", ReadableItem.self)).printedPageCount()).fixtureJSON
      },
    ])
  }
}
