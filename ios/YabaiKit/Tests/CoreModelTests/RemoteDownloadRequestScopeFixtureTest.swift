import Foundation
import Testing
@testable import CoreModel

struct RemoteDownloadRequestScopeFixtureTest {
  @Test(.enabled(if: fixtureExists("RemoteDownloadRequestScope")))
  func kotlinFixtures() throws {
    try runFixtures("RemoteDownloadRequestScope", handlers: [
      "trackedRemoteDownloadItemIds": { i in
        try (trackedRemoteDownloadItemIds(selectedItem: i.value("selectedItem"), items: i.value("items"))).fixtureJSON
      },
    ])
  }
}
