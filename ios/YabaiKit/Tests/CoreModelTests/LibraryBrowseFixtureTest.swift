import Foundation
import Testing
@testable import CoreModel

struct LibraryBrowseFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryBrowse")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryBrowse", handlers: [
      "ReadableItem.libraryBrowseValues": { i in
        try ((i.value("item", ReadableItem.self)).libraryBrowseValues(i.value("row"), i.value("sorting"), readingStatus: i.value("readingStatus"))).fixtureJSON
      },
      "LibraryReadingStatus.libraryBrowseLabel": { i in
        try ((i.value("status", LibraryReadingStatus.self)).libraryBrowseLabel).fixtureJSON
      },
    ])
  }
}
