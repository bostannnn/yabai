import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct JournalDaoTest {
  @Test(arguments: [SourceType.KAVITA, .GRIMMORY])
  func stalePullKeepsUploadedReview(source: SourceType) async throws {
    let dao = JournalDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let old = journalEntry(itemId: "book", reviewText: "old", syncState: "CLEAN").copy {
      $0.sourceType = source.rawValue
      if source == .GRIMMORY { $0.remoteReviewNoteId = "9" }
    }
    let pending = old.copy { $0.itemId = "pending"; $0.syncState = "DIRTY"; $0.reviewText = "waiting" }
    let removed = old.copy { $0.itemId = "removed"; $0.rating = nil }
    let deletedLocally = old.copy { $0.itemId = "local deletion" }
    try await dao.insertJournalEntries(entries: [old, pending, removed, deletedLocally])
    let start = try await dao.getCleanJournalEntriesForSource(sourceType: source.rawValue)
    let pull = JournalPull(source: source, clean: start.compactMap { $0.toDomainOrNull() })

    // History is still loading. The edit can share the previous timestamp, and
    // an upload already pending when the pull started can settle without an edit.
    let edit = old.copy { $0.reviewText = "new"; $0.syncState = "DIRTY" }
    try await dao.insertJournalEntry(entry: edit)
    for entry in [edit, pending] {
      try await dao.settleJournalEntry(uploaded: entry, syncState: "CLEAN", note: .unchanged)
    }
    try await dao.deleteItemJournal(itemId: deletedLocally.itemId)
    try await JournalPull.$current.withValue(pull) {
      try await dao.replaceCleanSourceJournalCache(
        sourceType: source.rawValue, events: [], entries: [old, deletedLocally],
        preserveRatingOnlyEntriesWhenIncomingMissing: source == .KAVITA)
    }
    #expect(try await dao.getJournalEntry(itemId: "book") == edit.copy { $0.syncState = "CLEAN" })
    #expect(try await dao.getJournalEntry(itemId: "pending") == pending.copy { $0.syncState = "CLEAN" })
    #expect(try await dao.getJournalEntry(itemId: removed.itemId) == nil)
    #expect(try await dao.getJournalEntry(itemId: deletedLocally.itemId) == nil)
  }

  @Test(arguments: [SourceType.KAVITA, .GRIMMORY])
  func aJournalRemovedDuringAPullTakesItsHistoryAlong(source: SourceType) async throws {
    let dao = JournalDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    func entry(_ id: String, _ state: String) -> ItemJournalEntryEntity {
      journalEntry(itemId: id, reviewText: "text", syncState: state).copy { $0.sourceType = source.rawValue }
    }
    func event(_ id: String) -> JournalReadingEventEntity {
      journalEvent(id: "event-\(id)", itemId: id, occurredAt: 150).copy { $0.sourceType = source.rawValue }
    }
    func session(_ id: String) -> JournalReadingSessionEntity {
      journalSession(id: "session-\(id)", itemId: id, syncState: "CLEAN").copy { $0.sourceType = source.rawValue }
    }
    // Removed below: a synced review, one still to be sent, and a book with reading history alone.
    let removed = ["synced", "unsent", "history only"], kept = ["kept", "kept history"]
    try await dao.insertJournalEntries(
      entries: [entry("synced", "CLEAN"), entry("unsent", "DIRTY"), entry("kept", "CLEAN")])
    for id in removed + kept { try await dao.insertReadingSession(session: session(id)) }
    let known = try await dao.getJournalItemIdsForSource(sourceType: source.rawValue)
    #expect(Set(known) == Set(removed + kept))
    let start = try await dao.getCleanJournalEntriesForSource(sourceType: source.rawValue)

    for id in removed { try await dao.deleteItemJournal(itemId: id) }
    let incoming = removed + kept + ["new"]
    let pull = JournalPull(source: source, clean: start.compactMap { $0.toDomainOrNull() }, items: ModelStringSet(known))
    try await JournalPull.$current.withValue(pull) {
      try await dao.replaceCleanSourceJournalCache(
        sourceType: source.rawValue, events: incoming.map(event),
        entries: ["synced", "unsent", "kept", "new"].map { entry($0, "CLEAN") }, sessions: incoming.map(session),
        preserveRatingOnlyEntriesWhenIncomingMissing: source == .KAVITA)
    }
    #expect(Set(try await dao.getJournalItemIdsForSource(sourceType: source.rawValue)) == Set(kept + ["new"]))
    for id in kept + ["new"] { #expect(try await dao.getReadingSessionsForItem(itemId: id).count == 1) }
    #expect(try await dao.getJournalEntry(itemId: "new") != nil)
  }

  @Test(arguments: [SourceType.KAVITA, .GRIMMORY])
  func unchangedCleanReviewsFollowServerEditsAndDeletions(source: SourceType) async throws {
    let dao = JournalDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let old = journalEntry(itemId: "book", reviewText: "old", syncState: "CLEAN").copy {
      $0.sourceType = source.rawValue
    }
    let removed = old.copy { $0.itemId = "removed"; $0.rating = nil }
    try await dao.insertJournalEntries(entries: [old, removed])
    let start = try await dao.getCleanJournalEntriesForSource(sourceType: source.rawValue)
    try #require(start.count == 2)
    let remote = old.copy { $0.reviewText = "server edit" }
    let pull = JournalPull(source: source, clean: start.compactMap { $0.toDomainOrNull() })
    try await JournalPull.$current.withValue(pull) {
      try await dao.replaceCleanSourceJournalCache(
        sourceType: source.rawValue, events: [], entries: [remote],
        preserveRatingOnlyEntriesWhenIncomingMissing: source == .KAVITA)
    }
    #expect(try await dao.getJournalEntry(itemId: "book") == remote)
    #expect(try await dao.getJournalEntry(itemId: "removed") == nil)
  }

  @Test(arguments: [false, true])
  func editDuringNoteCreationOrDeletion(deleting: Bool) async throws {
    let dao = JournalDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let uploaded = journalEntry(
      itemId: "book", reviewText: deleting ? "" : "old", syncState: "DIRTY",
      remoteReviewNoteId: deleting ? "9" : nil
    ).copy { $0.sourceType = "GRIMMORY" }
    let edited = uploaded.copy { $0.reviewText = "new" }
    try await dao.insertJournalEntry(entry: uploaded)
    try await dao.insertJournalEntry(entry: edited)
    let id: String? = deleting ? nil : "12"
    try await dao.settleJournalEntry(uploaded: uploaded, syncState: "CLEAN", note: .replace(id))
    let expected = edited.copy { $0.remoteReviewNoteId = id }
    #expect(try await dao.getJournalEntry(itemId: "book") == expected)

    let newer = uploaded.copy { $0.remoteReviewNoteId = "15" }
    try await dao.insertJournalEntry(entry: newer)
    try await dao.settleJournalEntry(uploaded: uploaded, syncState: "CLEAN", note: .replace(id))
    #expect(try await dao.getJournalEntry(itemId: "book") == newer)
  }

  @Test func uploadSettlementChecksEachFieldAndAllowsNilRating() async throws {
    let dao = JournalDao(database: try UnifiedReaderDatabaseFactory.inMemory())
    let original = journalEntry(itemId: "book", reviewText: "old", syncState: "DIRTY", remoteReviewNoteId: "9")
    for edited in [
      original.copy { $0.rating = nil },
      original.copy { $0.rating = 8 },
      original.copy { $0.updatedAtEpochMillis += 1 },
      original.copy { $0.reviewText = "new" },
    ] {
      try await dao.insertJournalEntry(entry: edited)
      try await dao.settleJournalEntry(uploaded: original, syncState: "CLEAN", note: .replace(nil))
      let waiting = edited.copy { $0.remoteReviewNoteId = nil }
      #expect(try await dao.getJournalEntry(itemId: "book") == waiting)
      try await dao.settleJournalEntry(uploaded: original, syncState: "FAILED", note: .unchanged)
      #expect(try await dao.getJournalEntry(itemId: "book") == waiting)
      try await dao.settleJournalEntry(uploaded: waiting, syncState: "CLEAN", note: .replace(nil))
      let saved = try #require(try await dao.getJournalEntry(itemId: "book"))
      #expect(saved.syncState == "CLEAN")
      #expect(saved.remoteReviewNoteId == nil)
    }
  }

  @Test("replace clean source journal cache preserves dirty local entry conflicts")
  func test1() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(itemId: "dirty-item", reviewText: "local", syncState: "DIRTY"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [],
      entries: [
        journalEntry(itemId: "dirty-item", reviewText: "remote", syncState: "CLEAN"),
        journalEntry(itemId: "clean-item", reviewText: "remote clean", syncState: "CLEAN"),
      ])

    expectEqual("local", try await dao.getJournalEntry(itemId: "dirty-item")?.reviewText)
    expectEqual("DIRTY", try await dao.getJournalEntry(itemId: "dirty-item")?.syncState)
    expectEqual("remote clean", try await dao.getJournalEntry(itemId: "clean-item")?.reviewText)
    expectEqual("CLEAN", try await dao.getJournalEntry(itemId: "clean-item")?.syncState)

  }
  @Test("replace clean source journal cache can preserve existing clean review fields")
  func test2() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(
        itemId: "clean-item", reviewText: "cached review", syncState: "CLEAN",
        remoteReviewNoteId: "note-12"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [],
      entries: [journalEntry(itemId: "clean-item", reviewText: "", syncState: "CLEAN")],
      preserveReviewFieldsWhenIncomingBlank: true)

    expectEqual("cached review", try await dao.getJournalEntry(itemId: "clean-item")?.reviewText)
    expectEqual("note-12", try await dao.getJournalEntry(itemId: "clean-item")?.remoteReviewNoteId)

  }
  @Test("replace clean source journal cache can preserve review only clean rows")
  func test3() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(
        itemId: "review-only-item", reviewText: "cached review", syncState: "CLEAN",
        remoteReviewNoteId: "note-12", remoteUpdatedAtEpochMillis: 999))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [], preserveReviewFieldsWhenIncomingBlank: true)

    expectEqual(
      "cached review", try await dao.getJournalEntry(itemId: "review-only-item")?.reviewText)
    expectEqual(
      "note-12", try await dao.getJournalEntry(itemId: "review-only-item")?.remoteReviewNoteId)
    expectEqual(nil, try await dao.getJournalEntry(itemId: "review-only-item")?.rating)
    expectEqual(
      100, try await dao.getJournalEntry(itemId: "review-only-item")?.updatedAtEpochMillis)
    expectEqual(
      nil, try await dao.getJournalEntry(itemId: "review-only-item")?.remoteUpdatedAtEpochMillis)

  }
  @Test("replace clean source journal cache can preserve review only rating when requested")
  func test4() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(
        itemId: "review-only-item", reviewText: "cached review", syncState: "CLEAN",
        remoteReviewNoteId: "note-12"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [], preserveReviewFieldsWhenIncomingBlank: true,
      preserveRatingWhenIncomingBlank: true)

    expectEqual(
      "cached review", try await dao.getJournalEntry(itemId: "review-only-item")?.reviewText)
    expectEqual(7, try await dao.getJournalEntry(itemId: "review-only-item")?.rating)

  }
  @Test("replace clean source journal cache can preserve existing clean events")
  func test5() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingEvent(
      event: journalEvent(id: "cached-event", itemId: "item-1", occurredAt: 100))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA",
      events: [journalEvent(id: "incoming-event", itemId: "item-2", occurredAt: 200)], entries: [],
      preserveReadingEventsWhenIncomingIncomplete: true)

    let eventIds = try await dao.getReadingEvents().map(\.id).asSet()
    expectEqual(["cached-event", "incoming-event"], eventIds)

  }
  @Test("replace clean source journal cache can replace clean events for scoped items")
  func test6() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingEvent(
      event: journalEvent(id: "preserved-event", itemId: "item-1", occurredAt: 100))
    try await dao.insertReadingEvent(
      event: journalEvent(id: "stale-event", itemId: "item-2", occurredAt: 150))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA",
      events: [journalEvent(id: "fresh-event", itemId: "item-2", occurredAt: 200)], entries: [],
      preserveReadingEventsWhenIncomingIncomplete: true, readingEventReplacementItemIds: ["item-2"])

    let eventIds = try await dao.getReadingEvents().map(\.id).asSet()
    expectEqual(["preserved-event", "fresh-event"], eventIds)

  }
  @Test("replace clean source journal cache can replace clean journal entries for scoped items")
  func test7() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(itemId: "preserved-item", reviewText: "", syncState: "CLEAN"))
    try await dao.insertJournalEntry(
      entry: journalEntry(itemId: "stale-item", reviewText: "", syncState: "CLEAN"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [],
      entries: [journalEntry(itemId: "stale-item", reviewText: "fresh", syncState: "CLEAN")],
      journalEntryReplacementItemIds: ["stale-item"])

    expectEqual(7, try await dao.getJournalEntry(itemId: "preserved-item")?.rating)
    expectEqual("fresh", try await dao.getJournalEntry(itemId: "stale-item")?.reviewText)

  }
  @Test("replace clean source journal cache can preserve missing rating only entries")
  func test8() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(itemId: "rating-only-item", reviewText: "", syncState: "CLEAN"))
    try await dao.insertJournalEntry(
      entry: journalEntry(
        itemId: "review-backed-item", reviewText: "deleted remotely", syncState: "CLEAN",
        remoteReviewNoteId: "review-1"))
    try await dao.insertJournalEntry(
      entry: journalEntry(itemId: "known-empty-item", reviewText: "", syncState: "CLEAN"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [],
      preserveRatingOnlyEntriesWhenIncomingMissing: true,
      ratingOnlyPreservationExcludedItemIds: ["known-empty-item"])

    expectEqual(7, try await dao.getJournalEntry(itemId: "rating-only-item")?.rating)
    expectEqual("", try await dao.getJournalEntry(itemId: "review-backed-item")?.reviewText)
    expectEqual(7, try await dao.getJournalEntry(itemId: "review-backed-item")?.rating)
    expectEqual(
      nil, try await dao.getJournalEntry(itemId: "review-backed-item")?.remoteReviewNoteId)
    expectEqual(nil, try await dao.getJournalEntry(itemId: "known-empty-item"))

  }
  @Test(
    "replace clean source journal cache preserves cached review with rating before rating only rows"
  )
  func test9() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(
        itemId: "review-with-rating", reviewText: "cached review", syncState: "CLEAN",
        remoteReviewNoteId: "review-1"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [], preserveReviewFieldsWhenIncomingBlank: true,
      preserveRatingWhenIncomingBlank: true, preserveRatingOnlyEntriesWhenIncomingMissing: true)

    expectEqual(
      "cached review", try await dao.getJournalEntry(itemId: "review-with-rating")?.reviewText)
    expectEqual(7, try await dao.getJournalEntry(itemId: "review-with-rating")?.rating)
    expectEqual(
      "review-1", try await dao.getJournalEntry(itemId: "review-with-rating")?.remoteReviewNoteId)

  }
  @Test("replace clean source journal cache replaces clean sessions and preserves dirty sessions")
  func test10() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingSession(
      session: journalSession(id: "dirty-session", itemId: "dirty-item", syncState: "DIRTY"))
    try await dao.insertReadingSession(
      session: journalSession(id: "old-clean-session", itemId: "clean-item", syncState: "CLEAN"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [],
      sessions: [journalSession(id: "new-clean-session", itemId: "clean-item", syncState: "CLEAN")])

    expectEqual(
      ["dirty-session"], try await dao.getReadingSessionsForItem(itemId: "dirty-item").map(\.id))
    expectEqual(
      ["new-clean-session"], try await dao.getReadingSessionsForItem(itemId: "clean-item").map(\.id)
    )

  }
  @Test("replace clean source journal cache preserves non-overlapping local clean sessions")
  func test11() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingSession(
      session: journalSession(
        id: "local:item-1:100:200", itemId: "item-1", syncState: "CLEAN", startedAt: 100,
        endedAt: 200))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [],
      sessions: [
        journalSession(
          id: "remote-session", itemId: "item-1", syncState: "CLEAN", startedAt: 300, endedAt: 400,
          remoteSessionId: "remote-1")
      ])

    expectEqual(
      ["local:item-1:100:200", "remote-session"],
      try await dao.getReadingSessionsForItem(itemId: "item-1").map(\.id).asSet())

  }
  @Test("replace clean source journal cache replaces overlapping local clean sessions")
  func test12() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingSession(
      session: journalSession(
        id: "local:item-1:100:200", itemId: "item-1", syncState: "CLEAN", startedAt: 100,
        endedAt: 200))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [],
      sessions: [
        journalSession(
          id: "remote-session", itemId: "item-1", syncState: "CLEAN", startedAt: 150, endedAt: 250,
          remoteSessionId: "remote-1")
      ])

    expectEqual(
      ["remote-session"], try await dao.getReadingSessionsForItem(itemId: "item-1").map(\.id))

  }
  @Test("replace clean source journal cache replaces overlapping legacy dirty local sessions")
  func test13() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingSession(
      session: journalSession(
        id: "local:item-1:100:200", itemId: "item-1", syncState: "DIRTY", startedAt: 100,
        endedAt: 200))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [],
      sessions: [
        journalSession(
          id: "remote-session", itemId: "item-1", syncState: "CLEAN", startedAt: 150, endedAt: 250,
          remoteSessionId: "remote-1")
      ])

    expectEqual(
      ["remote-session"], try await dao.getReadingSessionsForItem(itemId: "item-1").map(\.id))

  }
  @Test(
    "replace clean source journal cache preserves non-overlapping dirty local sessions as dirty")
  func test14() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingSession(
      session: journalSession(
        id: "local:item-1:100:200", itemId: "item-1", syncState: "DIRTY", startedAt: 100,
        endedAt: 200))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [],
      sessions: [
        journalSession(
          id: "remote-session", itemId: "item-1", syncState: "CLEAN", startedAt: 300, endedAt: 400,
          remoteSessionId: "remote-1")
      ])

    let sessions = try await dao.getReadingSessionsForItem(itemId: "item-1")
    expectEqual(["local:item-1:100:200", "remote-session"], sessions.map(\.id).asSet())
    expectEqual(
      ["local:item-1:100:200": "DIRTY", "remote-session": "CLEAN"],
      Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0.syncState) }))

  }
  @Test("replace clean source journal cache replaces overlapping failed local sessions")
  func test15() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertReadingSession(
      session: journalSession(
        id: "local:item-1:100:200", itemId: "item-1", syncState: "FAILED", startedAt: 100,
        endedAt: 200))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [],
      sessions: [
        journalSession(
          id: "remote-session", itemId: "item-1", syncState: "CLEAN", startedAt: 150, endedAt: 250,
          remoteSessionId: "remote-1")
      ])

    expectEqual(
      ["remote-session"], try await dao.getReadingSessionsForItem(itemId: "item-1").map(\.id))

  }
  @Test("replace clean source journal cache keeps what the reader kept on this device")
  func test16() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    let dao = JournalDao(database: database)
    try await dao.insertJournalEntry(
      entry: journalEntry(itemId: "gone-item", reviewText: "kept", syncState: "LOCAL_ONLY"))
    try await dao.insertReadingSession(
      session: journalSession(id: "session-gone", itemId: "gone-item", syncState: "LOCAL_ONLY"))
    try await dao.insertJournalEntry(
      entry: journalEntry(itemId: "clean-item", reviewText: "old", syncState: "CLEAN"))

    try await dao.replaceCleanSourceJournalCache(
      sourceType: "KAVITA", events: [], entries: [], sessions: [])

    expectEqual("kept", try await dao.getJournalEntry(itemId: "gone-item")?.reviewText)
    expectEqual("LOCAL_ONLY", try await dao.getJournalEntry(itemId: "gone-item")?.syncState)
    expectEqual(
      ["session-gone"], try await dao.getReadingSessionsForItem(itemId: "gone-item").map(\.id))
    expectEqual(nil, try await dao.getJournalEntry(itemId: "clean-item"))
    expectEqual([], try await dao.getDirtyJournalEntriesForSource(sourceType: "KAVITA"))
    expectEqual([], try await dao.getDirtyReadingSessionsForSource(sourceType: "KAVITA"))

  }
}
