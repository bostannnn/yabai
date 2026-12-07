import Foundation
import Testing
@testable import CoreModel

struct JournalReadingPaceFixtureTest {
  @Test(.enabled(if: fixtureExists("JournalReadingPace")))
  func kotlinFixtures() throws {
    try runFixtures("JournalReadingPace", handlers: [
      "JournalSnapshot.readingTimeLeftMillis": { i in
        try ((i.value("snapshot", JournalSnapshot.self)).readingTimeLeftMillis(i.value("itemId"), fraction: i.value("fraction"))).fixtureJSON
      },
    ])
  }
}
