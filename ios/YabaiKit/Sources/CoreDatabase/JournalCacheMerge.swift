import CoreModel
import GRDB

extension JournalDao {
  public func replaceCleanSourceJournalCache(
    sourceType: String,
    events: [JournalReadingEventEntity],
    entries: [ItemJournalEntryEntity],
    sessions: [JournalReadingSessionEntity] = [],
    preserveReviewFieldsWhenIncomingBlank: Bool = false,
    preserveRatingWhenIncomingBlank: Bool = false,
    preserveReadingEventsWhenIncomingIncomplete: Bool = false,
    preserveReadingSessionsWhenIncomingIncomplete: Bool = false,
    readingEventReplacementItemIds: ModelStringSet? = nil,
    readingSessionReplacementItemIds: ModelStringSet? = nil,
    journalEntryReplacementItemIds: ModelStringSet? = nil,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool = false,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet? = nil
  ) async throws {
    // Capture before GRDB dispatches the write to its database queue.
    let pull = JournalPull.current.flatMap { textEquals($0.source.rawValue, sourceType) ? $0 : nil }
    try await database.write { db in
      let protectedEventIds = ModelStringSet(
        try Self.getDirtyReadingEventIdsForSource(db, sourceType: sourceType))
      let localSessions = try Self.getLocalReadingSessionsForSource(db, sourceType: sourceType)
        .filter { local in !sessions.contains { $0.overlaps(local) } }
      let localIds = ModelStringSet(localSessions.map(\.id))
      let dirtyToReplace = ModelStringSet(
        try Self.getDirtyReadingSessionsForSource(db, sourceType: sourceType)
          .filter { dirty in sessions.contains { $0.overlaps(dirty) } }.map(\.id))
      var protectedSessions = ModelStringSet(
        try Self.getDirtyReadingSessionIdsForSource(db, sourceType: sourceType)
          .filter { !dirtyToReplace.contains($0) })
      for id in localIds { protectedSessions.insert(id) }
      var protectedEntries = ModelStringSet(
        try Self.getDirtyJournalEntryIdsForSource(db, sourceType: sourceType))
      let preserveFields = preserveReviewFieldsWhenIncomingBlank || preserveRatingOnlyEntriesWhenIncomingMissing
      // A book whose journal was removed during the pull has nothing left here: its history stays away with its entry.
      let left = pull == nil ? [] : ModelStringSet(try Self.getJournalItemIdsForSource(db, sourceType: sourceType))
      let removed = ModelStringSet(pull?.items.filter { !left.contains($0) } ?? [])
      let current: ModelStringMap<ItemJournalEntryEntity>
      if pull != nil || preserveFields {
        current = ModelStringMap(
          try Self.getCleanJournalEntriesForSource(db, sourceType: sourceType).map {
            ($0.itemId, $0)
          })
      } else {
        current = [:]
      }
      var replacementIds = journalEntryReplacementItemIds
      if let pull {
        for (id, row) in current where pull.clean[id] != row.toDomainOrNull() {
          protectedEntries.insert(id)
          if replacementIds == nil { replacementIds = ModelStringSet(current.keys) }
        }
        // A local deletion during the pull must not be undone by stale server text.
        for id in pull.clean.keys where current[id] == nil { protectedEntries.insert(id) }
        for id in removed { protectedEntries.insert(id) }
      }
      let clean = preserveFields ? current : [:]
      let merged = entries.filter { !protectedEntries.contains($0.itemId) }.map { entry in
        guard let existing = clean[entry.itemId], trimmed(entry.reviewText).isEmpty,
          existing.hasReviewCache
        else { return entry }
        return entry.copy {
          $0.rating = preserveRatingWhenIncomingBlank ? existing.rating : entry.rating
          $0.reviewText = existing.reviewText
          $0.reviewedAtEpochMillis = existing.reviewedAtEpochMillis
          $0.remoteEntryId = existing.remoteEntryId
          $0.remoteReviewNoteId = existing.remoteReviewNoteId
          $0.remoteUpdatedAtEpochMillis = [
            entry.remoteUpdatedAtEpochMillis, existing.remoteUpdatedAtEpochMillis,
          ].compactMap { $0 }.max()
        }
      }
      let mergedIds = ModelStringSet(merged.map(\.itemId))
      let reviews =
        preserveReviewFieldsWhenIncomingBlank
        ? clean.values.filter {
          !protectedEntries.contains($0.itemId) && !mergedIds.contains($0.itemId)
            && $0.hasReviewCache
        }.map { $0.reviewOnly(preserveRating: preserveRatingWhenIncomingBlank) } : []
      let reviewIds = ModelStringSet(reviews.map(\.itemId))
      let excluded = ratingOnlyPreservationExcludedItemIds ?? []
      let ratings =
        preserveRatingOnlyEntriesWhenIncomingMissing
        ? clean.values.filter {
          !protectedEntries.contains($0.itemId) && !mergedIds.contains($0.itemId)
            && !reviewIds.contains($0.itemId) && !excluded.contains($0.itemId) && $0.rating != nil
        }.map { $0.ratingOnly() } : []
      if let ids = readingEventReplacementItemIds {
        let nonblankIds = ids.filter { !trimmed($0).isEmpty }
        if !nonblankIds.isEmpty {
          try Self.deleteCleanReadingEventsForSourceItems(
            db, sourceType: sourceType, itemIds: nonblankIds)
        }
      } else if !preserveReadingEventsWhenIncomingIncomplete {
        try Self.deleteCleanReadingEventsForSource(db, sourceType: sourceType)
      }
      if let ids = readingSessionReplacementItemIds {
        let nonblankIds = ids.filter { !trimmed($0).isEmpty }
        if !nonblankIds.isEmpty {
          try Self.deleteCleanReadingSessionsForSourceItems(
            db, sourceType: sourceType, itemIds: nonblankIds)
        }
      } else if !preserveReadingSessionsWhenIncomingIncomplete {
        try Self.deleteCleanReadingSessionsForSource(db, sourceType: sourceType)
      }
      if !dirtyToReplace.isEmpty {
        try Self.deleteReadingSessionsByIds(db, sessionIds: Array(dirtyToReplace))
      }
      if let ids = replacementIds {
        let nonblankIds = ids.filter { !protectedEntries.contains($0) && !trimmed($0).isEmpty }
        for offset in stride(from: 0, to: nonblankIds.count, by: 900) {
          try Self.deleteCleanJournalEntriesForSourceItems(
            db, sourceType: sourceType, itemIds: Array(nonblankIds.dropFirst(offset).prefix(900)))
        }
      } else {
        try Self.deleteCleanJournalEntriesForSource(db, sourceType: sourceType)
      }
      try Self.insertReadingEvents(
        db, events: events.filter { !protectedEventIds.contains($0.id) && !removed.contains($0.itemId) })
      try Self.insertReadingSessions(
        db, sessions: localSessions + sessions.filter {
          !protectedSessions.contains($0.id) && !removed.contains($0.itemId)
        })
      try Self.insertJournalEntries(db, entries: merged + reviews + ratings)
    }
  }
}

extension ItemJournalEntryEntity {
  fileprivate var hasReviewCache: Bool {
    !trimmed(reviewText).isEmpty || remoteEntryId != nil || remoteReviewNoteId != nil
  }
  fileprivate func reviewOnly(preserveRating: Bool) -> Self {
    copy {
      $0.rating = preserveRating ? rating : nil
      $0.updatedAtEpochMillis = reviewedAtEpochMillis ?? 0
      $0.remoteUpdatedAtEpochMillis = nil
    }
  }
  fileprivate func ratingOnly() -> Self {
    copy {
      $0.reviewText = ""
      $0.remoteEntryId = nil
      $0.remoteReviewNoteId = nil
      $0.remoteUpdatedAtEpochMillis = nil
    }
  }
}

extension JournalReadingSessionEntity {
  fileprivate func overlaps(_ other: Self) -> Bool {
    textEquals(itemId, other.itemId) && startedAtEpochMillis < other.endedAtEpochMillis
      && endedAtEpochMillis > other.startedAtEpochMillis
  }
}
