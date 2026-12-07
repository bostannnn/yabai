import Foundation
import Testing
@testable import CoreModel

struct FinishedProgressJournalEventFixtureTest {
  @Test(.enabled(if: fixtureExists("FinishedProgressJournalEvent")))
  func kotlinFixtures() throws {
    try runFixtures("FinishedProgressJournalEvent", handlers: [
      "ReadableItem.finishedProgressJournalEvent": { i in
        try ((i.value("item", ReadableItem.self)).finishedProgressJournalEvent(sourceKey: i.value("sourceKey"), occurredAtEpochMillis: i.value("occurredAtEpochMillis"), toPercent: i.value("toPercent"), toPage: i.value("toPage"))).fixtureJSON
      },
    ])
  }
}
