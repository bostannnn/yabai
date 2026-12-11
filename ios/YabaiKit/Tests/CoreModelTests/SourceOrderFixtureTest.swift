import Testing
@testable import CoreModel

struct SourceOrderFixtureTest {
  @Test func kotlinFixtures() throws {
    try runFixtures("SourceOrder", handlers: [
      "Iterable.inRailOrder": { input in
        try input.value("sources", [SourceType].self).inRailOrder(input.value("sourceOrder")).fixtureJSON
      },
    ])
  }
}
