import Foundation
import Testing
@testable import CoreModel

struct RemoteDownloadActionItemsFixtureTest {
  @Test(.enabled(if: fixtureExists("RemoteDownloadActionItems")))
  func kotlinFixtures() throws {
    try runFixtures("RemoteDownloadActionItems", handlers: [
      "resolveRemoteDownloadActionItems": { i in
        try (resolveRemoteDownloadActionItems(selectedItem: i.value("selectedItem"), items: i.value("items"))).fixtureJSON
      },
    ])
  }
}
