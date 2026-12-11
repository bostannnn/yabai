import CoreModel
import Testing
@testable import CoreDatabase

struct JournalSourceGuardTest {
  @Test("all journal mappers preserve known rows and reject unknown sources", arguments: ["BOOKORBIT", "STUMP"])
  func knownAndUnknownSources(unknownSource: String) throws {
    for source in SourceType.allCases {
      let event = event(source.rawValue)
      let session = session(source.rawValue)
      let entry = entry(source.rawValue)
      #expect(try #require(event.toDomainOrNull()).toEntity() == event)
      #expect(try #require(session.toDomainOrNull()).toEntity() == session)
      #expect(try #require(entry.toDomainOrNull()).toEntity() == entry)
      #expect(event.copy { $0.sourceType = unknownSource }.toDomainOrNull() == nil)
      #expect(session.copy { $0.sourceType = unknownSource }.toDomainOrNull() == nil)
      #expect(entry.copy { $0.sourceType = unknownSource }.toDomainOrNull() == nil)
    }
  }
  @Test("other enum defaults still apply to known journal rows")
  func enumDefaults() throws {
    let event = event("LOCAL").copy {
      $0.itemKind = "BOOK"; $0.format = "EPUB"; $0.eventType = "CONTINUED"; $0.syncState = "CLEAN"
    }
    let session = session("LOCAL").copy {
      $0.itemKind = "BOOK"; $0.format = "EPUB"; $0.mediaType = "BOOK"; $0.syncState = "CLEAN"
    }
    let entry = entry("LOCAL").copy {
      $0.itemKind = "BOOK"; $0.format = "EPUB"; $0.syncState = "CLEAN"
    }
    #expect(try #require(event.copy {
      $0.itemKind = "FUTURE"; $0.format = "FUTURE"; $0.eventType = "FUTURE"; $0.syncState = "FUTURE"
    }.toDomainOrNull()).toEntity() == event)
    #expect(try #require(session.copy {
      $0.itemKind = "FUTURE"; $0.format = "FUTURE"; $0.mediaType = "FUTURE"; $0.syncState = "FUTURE"
    }.toDomainOrNull()).toEntity() == session)
    #expect(try #require(entry.copy {
      $0.itemKind = "FUTURE"; $0.format = "FUTURE"; $0.syncState = "FUTURE"
    }.toDomainOrNull()).toEntity() == entry)
  }
}
private func event(_ source: String) -> JournalReadingEventEntity {
  JournalReadingEventEntity(
    id: "event", itemId: "item", sourceType: source, libraryId: "library", itemTitle: "Title", coverUrl: "cover",
    itemKind: "COMIC", format: "CBZ", eventType: "FINISHED", fromPercent: 0.1, toPercent: 1.0,
    fromPage: 1, toPage: 10, pageCount: 10, occurredAtEpochMillis: 123,
    remoteEventId: "remote-event", remoteUpdatedAtEpochMillis: 456, syncState: "DIRTY")
}
private func session(_ source: String) -> JournalReadingSessionEntity {
  JournalReadingSessionEntity(
    id: "session", itemId: "item", sourceType: source, libraryId: "library", itemTitle: "Title", coverUrl: "cover",
    itemKind: "COMIC", format: "CBZ", mediaType: "COMIC", startedAtEpochMillis: 123, endedAtEpochMillis: 456,
    durationMillis: 333, fromPercent: 0.1, toPercent: 1.0, fromPage: 1, toPage: 10, pageCount: 10,
    remoteSessionId: "remote-session", remoteUpdatedAtEpochMillis: 789, syncState: "FAILED")
}
private func entry(_ source: String) -> ItemJournalEntryEntity {
  ItemJournalEntryEntity(
    itemId: "item", sourceType: source, libraryId: "library", itemTitle: "Title", coverUrl: "cover",
    itemKind: "COMIC", format: "CBZ", rating: 7, reviewText: "Review", reviewedAtEpochMillis: 123,
    updatedAtEpochMillis: 456, remoteEntryId: "remote-entry", remoteReviewNoteId: "note",
    remoteUpdatedAtEpochMillis: 789, syncState: "DIRTY")
}
