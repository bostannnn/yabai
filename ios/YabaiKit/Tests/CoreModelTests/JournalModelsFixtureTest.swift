import Foundation
import Testing
@testable import CoreModel

struct JournalModelsFixtureTest {
  @Test(.enabled(if: fixtureExists("JournalModels")))
  func kotlinFixtures() throws {
    try runJournalFixtures(handlers: [
      "classifyJournalMedia": { i in
        try (classifyJournalMedia(sourceType: i.value("sourceType"), itemKind: i.value("itemKind"), format: i.value("format"))).fixtureJSON
      },
      "ReadableItem.journalMediaType": { i in
        try ((i.value("item", ReadableItem.self)).journalMediaType()).fixtureJSON
      },
      "ReadableItem.toJournalEntry": { i in
        try ((i.value("item", ReadableItem.self)).toJournalEntry(rating: i.value("rating"), reviewText: i.value("reviewText"), reviewedAtEpochMillis: i.value("reviewedAtEpochMillis"), updatedAtEpochMillis: i.value("updatedAtEpochMillis"))).fixtureJSON
      },
      "JournalItemRef.toJournalEntry": { i in
        try ((i.value("item", JournalItemRef.self)).toJournalEntry(rating: i.value("rating"), reviewText: i.value("reviewText"), reviewedAtEpochMillis: i.value("reviewedAtEpochMillis"), updatedAtEpochMillis: i.value("updatedAtEpochMillis"))).fixtureJSON
      },
      "JournalReadingEvent.toItemRef": { i in
        try ((i.value("event", JournalReadingEvent.self)).toItemRef()).fixtureJSON
      },
      "JournalReadingSession.toItemRef": { i in
        try ((i.value("session", JournalReadingSession.self)).toItemRef()).fixtureJSON
      },
      "ItemJournalEntry.toItemRef": { i in
        try ((i.value("entry", ItemJournalEntry.self)).toItemRef()).fixtureJSON
      },
      "JournalItemRef.displayTitle": { i in
        try ((i.value("item", JournalItemRef.self)).displayTitle).fixtureJSON
      },
      "JournalItemRef.displaySubtitle": { i in
        try ((i.value("item", JournalItemRef.self)).displaySubtitle).fixtureJSON
      },
      "JournalFacetRow.count": { i in
        try ((i.value("row", JournalFacetRow.self)).count).fixtureJSON
      },
      "JournalItemSummary.startedAtEpochMillis": { i in
        try ((i.value("summary", JournalItemSummary.self)).startedAtEpochMillis).fixtureJSON
      },
      "JournalItemSummary.finishedAtEpochMillis": { i in
        try ((i.value("summary", JournalItemSummary.self)).finishedAtEpochMillis).fixtureJSON
      },
      "JournalItemSummary.lastActivityAtEpochMillis": { i in
        try ((i.value("summary", JournalItemSummary.self)).lastActivityAtEpochMillis).fixtureJSON
      },
      "JournalItemSummary.continuedDatesEpochMillis": { i in
        try ((i.value("summary", JournalItemSummary.self)).continuedDatesEpochMillis).fixtureJSON
      },
      "JournalItemSummary.isFinished": { i in
        try ((i.value("summary", JournalItemSummary.self)).isFinished).fixtureJSON
      },
      "JournalItemSummary.totalReadingTimeMillis": { i in
        try ((i.value("summary", JournalItemSummary.self)).totalReadingTimeMillis).fixtureJSON
      },
      "JournalItemSummary.sessionCount": { i in
        try ((i.value("summary", JournalItemSummary.self)).sessionCount).fixtureJSON
      },
      "JournalItemSummary.latestSession": { i in
        try ((i.value("summary", JournalItemSummary.self)).latestSession).fixtureJSON
      },
      "JournalItemSummary.latestProgressLabel": { i in
        try ((i.value("summary", JournalItemSummary.self)).latestProgressLabel).fixtureJSON
      },
      "JournalItemSummary.finishedAtWithin": { i in
        try ((i.value("summary", JournalItemSummary.self)).finishedAtWithin(startEpochMillis: i.value("startEpochMillis"), endEpochMillis: i.value("endEpochMillis"))).fixtureJSON
      },
      "JournalSnapshot.entryByItemId": { i in
        try ((i.value("snapshot", JournalSnapshot.self)).entryByItemId).fixtureJSON
      },
      "periodBounds": { i in
        let bounds = try periodBounds(period: i.value("period"), nowEpochMillis: i.value("nowEpochMillis"), timeZone: fixtureZone(i))
        return .object([("first", bounds.0.fixtureJSON), ("second", bounds.1.fixtureJSON)])
      },
    ])
  }
}
