import Foundation
import Testing
@testable import CoreModel

struct ServerTimestampsFixtureTest {
  @Test(.enabled(if: fixtureExists("ServerTimestamps")))
  func kotlinFixtures() throws {
    try runFixtures("ServerTimestamps", handlers: [
      "String?.toServerEpochMillisOrNull": { i in
        try (toServerEpochMillisOrNull(i.value("text"))).fixtureJSON
      },
    ])
  }
}
