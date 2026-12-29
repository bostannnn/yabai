import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryJournalSyncSupport.kt.

public let GRIMMORY_UNIFIED_READER_REVIEW_TITLE = "Unified Reader Review"
public let GRIMMORY_UNIFIED_READER_REVIEW_CFI = "unified-reader-review"

func rethrowGrimmoryCancellationOrUnauthorized(_ error: any Error) throws {
  if error is CancellationError || error is GrimmoryUnauthorizedException { throw error }
  if let urlError = error as? URLError, urlError.code == .cancelled { throw CancellationError() }
  try Task.checkCancellation()
}
/// `knownAtStart`: the books the journal knew when the sync began, minutes ago or before a renewed sign-in.
public func pullGrimmoryJournalCache(
  api: any GrimmoryApi, accessToken: String, entries: [GrimmoryBookCatalogEntry],
  journalRepository: (any JournalRepository)?, changedBooksOnly: Bool = false,
  knownAtStart: ModelStringSet = [],
  onBookHistoryLoaded: @Sendable (Int, Int) -> Void = { _, _ in }
) async throws {
  guard let repository = journalRepository else { return }
  // The ids first: a book removed between the two reads then counts as removed.
  let known = knownAtStart.union(try await repository.getJournalItemIdsForSource(sourceType: .GRIMMORY))
  let start = try await repository.getCleanJournalEntriesForSource(sourceType: .GRIMMORY)
  let changed: ModelStringSet?
  if changedBooksOnly {
    guard
      let scope = grimmoryJournalPullScope(entries: entries, storedEntries: start)
    else { return }
    changed = scope
  } else {
    changed = nil
  }
  let items = ModelOrderedMap(
    entries.compactMap { e in e.item.remoteId.flatMap(grimmoryLongOrNull).map { ($0, e.item) } })
  let reviews: [ItemJournalEntry]
  let preserveReviews: Bool
  do {
    let notes = try await api.getNotebookEntriesExport(
      accessToken: accessToken, types: ["NOTE"], search: GRIMMORY_UNIFIED_READER_REVIEW_TITLE)
    reviews = notes.toReviewJournalEntries(items)
    preserveReviews = false
  } catch {
    try rethrowGrimmoryCancellationOrUnauthorized(error)
    reviews = []
    preserveReviews = true
  }
  let candidates = entries.filter {
    $0.shouldFetchReadingSessions() && (changed?.contains($0.item.id) ?? true)
  }
  let pulls = try await pullReadingSessions(
    api: api, token: accessToken, entries: candidates, onLoaded: onBookHistoryLoaded)
  try Task.checkCancellation()
  let failed = ModelStringSet(pulls.compactMap(\.failedItemId))
  let journalEntries = mergeReviewEntries(entries.compactMap { $0.toJournalEntry() }, reviews).map {
    entry in
    failed.contains(entry.itemId) ? entry.copy { $0.remoteUpdatedAtEpochMillis = nil } : entry
  }
  let events = pulls.flatMap(\.events)
  let sessions = pulls.flatMap(\.sessions)
  let finished = ModelStringSet(events.filter { $0.eventType == .FINISHED }.map(\.itemId))
  let replacements: ModelStringSet?
  if let changed {
    replacements = ModelStringSet(changed.filter { !failed.contains($0) })
  } else if !failed.isEmpty {
    replacements = ModelStringSet(entries.map { $0.item.id }.filter { !failed.contains($0) })
  } else {
    replacements = nil
  }
  let progressEvents = entries.filter { replacements?.contains($0.item.id) ?? true }.compactMap {
    $0.toFinishedProgressJournalEvent()
  }.filter { !finished.contains($0.itemId) }
  try await JournalPull.$current.withValue(JournalPull(source: .GRIMMORY, clean: start, items: known)) {
    try await repository.replaceCleanSourceJournalCache(
      sourceType: .GRIMMORY, events: events + progressEvents, entries: journalEntries,
      sessions: sessions,
      preserveReviewFieldsWhenIncomingBlank: preserveReviews, preserveRatingWhenIncomingBlank: false,
      preserveReadingEventsWhenIncomingIncomplete: !failed.isEmpty,
      preserveReadingSessionsWhenIncomingIncomplete: !failed.isEmpty,
      readingEventReplacementItemIds: replacements, readingSessionReplacementItemIds: replacements,
      journalEntryReplacementItemIds: nil, preserveRatingOnlyEntriesWhenIncomingMissing: false,
      ratingOnlyPreservationExcludedItemIds: nil)
  }
}
private struct GrimmoryReadingSessionPullEntry: Sendable {
  var events: [JournalReadingEvent] = []
  var sessions: [JournalReadingSession] = []
  var failedItemId: String? = nil
}
private func pullReadingSessions(
  api: any GrimmoryApi, token: String, entries: [GrimmoryBookCatalogEntry],
  onLoaded: @Sendable (Int, Int) -> Void
) async throws -> [GrimmoryReadingSessionPullEntry] {
  let total = entries.count
  let reportEvery = max(1, entries.count / 40)
  if total > 0 { onLoaded(0, total) }
  // Structured children belong to the caller. Refill four slots; preserve input order
  // in the result and serialize progress reports in this parent task.
  return try await withThrowingTaskGroup(of: (Int, GrimmoryReadingSessionPullEntry).self) { group in
    func load(_ index: Int) async throws -> (Int, GrimmoryReadingSessionPullEntry) {
      let entry = entries[index]
      guard let bookId = entry.item.remoteId else {
        return (index, GrimmoryReadingSessionPullEntry())
      }
      do {
        let sessions = try await api.getReadingSessionsForBook(accessToken: token, bookId: bookId)
        return (
          index,
          GrimmoryReadingSessionPullEntry(
            events: sessions.toJournalEvents(entry.item),
            sessions: sessions.toJournalSessions(entry.item))
        )
      } catch {
        try rethrowGrimmoryCancellationOrUnauthorized(error)
        return (index, GrimmoryReadingSessionPullEntry(failedItemId: entry.item.id))
      }
    }
    var result = [GrimmoryReadingSessionPullEntry](
      repeating: GrimmoryReadingSessionPullEntry(), count: total)
    var next = 0
    var loaded = 0
    while next < min(4, total) {
      let index = next
      group.addTask { try await load(index) }
      next += 1
    }
    while let (index, pull) = try await group.next() {
      result[index] = pull
      loaded += 1
      if loaded == total || loaded % reportEvery == 0 { onLoaded(loaded, total) }
      if next < total {
        let index = next
        group.addTask { try await load(index) }
        next += 1
      }
    }
    return result
  }
}
private func mergeReviewEntries(_ entries: [ItemJournalEntry], _ reviews: [ItemJournalEntry])
  -> [ItemJournalEntry]
{
  if reviews.isEmpty { return entries }
  let byId = ModelStringMap(reviews.map { ($0.itemId, $0) })
  let merged = entries.map { entry in
    guard let review = byId[entry.itemId] else { return entry }
    return entry.copy {
      $0.reviewText = review.reviewText
      $0.reviewedAtEpochMillis = review.reviewedAtEpochMillis
      $0.updatedAtEpochMillis = max(entry.updatedAtEpochMillis, review.updatedAtEpochMillis)
      $0.remoteReviewNoteId = review.remoteReviewNoteId
      $0.remoteUpdatedAtEpochMillis = [
        entry.remoteUpdatedAtEpochMillis, review.remoteUpdatedAtEpochMillis,
      ].compactMap { $0 }.max()
    }
  }
  let existing = ModelStringSet(merged.map(\.itemId))
  return merged + reviews.filter { !existing.contains($0.itemId) }
}
// One Grimmory server per journal. The catalog and background paths share the repository
// even when the API client, address or access token changes.
private let uploadingJournals = CurrentValueFlow<Set<ObjectIdentifier>>([])

@discardableResult public func pushDirtyGrimmoryJournalEntries(
  api: any GrimmoryApi, accessToken: String, entries: [ReadableItem],
  journalRepository: (any JournalRepository)?,
  pushJournalEntries: Bool = true, pushReadingSessions: Bool = true,
  itemsAreWholeCatalog: Bool = false
) async throws -> [any Error] {
  guard let repository = journalRepository, pushJournalEntries || pushReadingSessions else {
    return []
  }
  let key = ObjectIdentifier(repository as AnyObject)
  var acquired = false
  for try await active in uploadingJournals where !active.contains(key) {
    uploadingJournals.update { acquired = $0.insert(key).inserted }
    if acquired { break }
  }
  guard acquired else { throw CancellationError() }
  defer { uploadingJournals.update { $0.remove(key) } }
  try Task.checkCancellation()
  var failures: [any Error] = []
  let items = ModelStringMap(entries.map { ($0.id, $0) })
  if pushJournalEntries {
    for entry in try await repository.getDirtyJournalEntriesForSource(sourceType: .GRIMMORY) {
      guard let item = items[entry.itemId] else {
        if itemsAreWholeCatalog {
          try await repository.settleJournalEntry(uploaded: entry, syncState: .CLEAN, note: .unchanged)
        }
        continue
      }
      var syncedNote = entry.remoteReviewNoteId
      do {
        guard let bookId = item.remoteId else {
          throw GrimmoryError("Grimmory journal entry \(entry.itemId) has no remote book id")
        }
        if let rating = entry.rating {
          _ = try await api.updatePersonalRating(
            accessToken: accessToken, bookId: bookId, rating: clamped(rating, 1, 10))
        } else {
          _ = try await api.resetPersonalRating(accessToken: accessToken, bookId: bookId)
        }
        let noteId: String?
        if let existing = entry.remoteReviewNoteId {
          noteId = existing
        } else {
          let notes = try await api.getNotebookEntriesExport(
            accessToken: accessToken, types: ["NOTE"], search: GRIMMORY_UNIFIED_READER_REVIEW_TITLE)
          noteId = notes.firstReservedReviewNoteForBook(grimmoryLongOrNull(bookId))?.id.map(
            String.init)
        }
        if nonblank(entry.reviewText) == nil, let noteId {
          try await api.deleteBookNoteV2(accessToken: accessToken, noteId: noteId)
          syncedNote = nil
        } else if nonblank(entry.reviewText) != nil, let noteId {
          let note = try await api.updateBookNoteV2(
            accessToken: accessToken, noteId: noteId, noteContent: entry.reviewText,
            chapterTitle: GRIMMORY_UNIFIED_READER_REVIEW_TITLE)
          syncedNote = note.id.map(String.init) ?? noteId
        } else if nonblank(entry.reviewText) != nil {
          let note = try await api.createBookNoteV2(
            accessToken: accessToken, bookId: bookId, cfi: GRIMMORY_UNIFIED_READER_REVIEW_CFI,
            noteContent: entry.reviewText, chapterTitle: GRIMMORY_UNIFIED_READER_REVIEW_TITLE,
            selectedText: GRIMMORY_UNIFIED_READER_REVIEW_TITLE)
          guard let id = note.id else {
            throw GrimmoryError("Created Grimmory review note did not include an id")
          }
          syncedNote = String(id)
        }
      } catch {
        try rethrowGrimmoryCancellationOrUnauthorized(error)
        if isRetryableNetworkFailure(error) { throw error }
        failures.append(error)
        try await repository.settleJournalEntry(uploaded: entry, syncState: .FAILED, note: .unchanged)
        continue
      }
      // Finish the accepted upload's write under the lock before propagating cancellation.
      try await Task { [syncedNote] in
        try await repository.settleJournalEntry(
          uploaded: entry, syncState: .CLEAN, note: .replace(syncedNote))
      }.value
      try Task.checkCancellation()
    }
  }
  if pushReadingSessions {
    for session in try await repository.getDirtyReadingSessionsForSource(sourceType: .GRIMMORY)
    where items[session.itemId] != nil {
      do {
        guard let item = items[session.itemId] else {
          throw GrimmoryError("No Grimmory catalog item for reading session \(session.itemId)")
        }
        try await api.createReadingSession(
          accessToken: accessToken, session: session.toGrimmoryReadingSessionRequest(item))
      } catch {
        try rethrowGrimmoryCancellationOrUnauthorized(error)
        if isRetryableNetworkFailure(error) { throw error }
        failures.append(error)
        try await repository.markReadingSessionSyncState(sessionId: session.id, syncState: .FAILED)
        continue
      }
      try await Task {
        try await repository.markReadingSessionSyncState(sessionId: session.id, syncState: .CLEAN)
      }.value
      try Task.checkCancellation()
    }
  }
  return failures
}
extension JournalReadingSession {
  fileprivate func toGrimmoryReadingSessionRequest(_ item: ReadableItem) throws
    -> GrimmoryReadingSessionRequest
  {
    guard let remote = item.remoteId else {
      throw GrimmoryError("Grimmory reading session \(id) has no remote book id")
    }
    guard let bookId = grimmoryLongOrNull(remote) else {
      throw GrimmoryError(
        "Grimmory reading session \(id) has non-numeric remote book id: \(remote)")
    }
    let start = fromPercent.map { Float(clamped($0, 0, 1) * 100) }
    let end = toPercent.map { Float(clamped($0, 0, 1) * 100) }
    let seconds = Int(clamped(durationMillis / 1000, 1, Int64(Int32.max)))
    let hours = seconds / 3600
    let minutes = (seconds % 3600) / 60
    let remainder = seconds % 60
    var labels: [String] = []
    if hours > 0 { labels.append("\(hours)h") }
    if minutes > 0 { labels.append("\(minutes)m") }
    if remainder > 0 || labels.isEmpty { labels.append("\(remainder)s") }
    return GrimmoryReadingSessionRequest(
      bookId: bookId, bookType: item.remoteFileType ?? item.format.rawValue,
      startTime: grimmoryInstant(startedAtEpochMillis),
      endTime: grimmoryInstant(endedAtEpochMillis), durationSeconds: seconds,
      durationFormatted: labels.joined(separator: " "), startProgress: start, endProgress: end,
      progressDelta: start.flatMap { s in end.map { $0 - s } },
      startLocation: fromPage.map(String.init), endLocation: toPage.map(String.init))
  }
}
private func finishedReadStatus(_ status: String?) -> Bool {
  status.map { ["read", "finished", "completed", "done"].contains(rootLower(trimmed($0))) } ?? false
}
extension GrimmoryBookCatalogEntry {
  func shouldFetchReadingSessions() -> Bool {
    progress != nil || nonblank(lastReadTime) != nil || nonblank(dateFinished) != nil
      || finishedReadStatus(readStatus)
  }
  func lastReadOrFinishedAtEpochMillis() -> Int64? {
    [toServerEpochMillisOrNull(dateFinished), toServerEpochMillisOrNull(lastReadTime)].compactMap {
      $0
    }.max()
  }
  fileprivate func toJournalEntry() -> ItemJournalEntry? {
    guard
      personalRating != nil || dateFinished != nil || lastReadTime != nil
        || finishedReadStatus(readStatus)
    else { return nil }
    let updated = lastReadOrFinishedAtEpochMillis() ?? currentEpochMillis()
    return ItemJournalEntry(
      itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
      itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
      rating: personalRating.map { clamped($0, 1, 10) }, reviewText: "", reviewedAtEpochMillis: nil,
      updatedAtEpochMillis: updated, remoteUpdatedAtEpochMillis: updated, syncState: .CLEAN)
  }
  fileprivate func toFinishedProgressJournalEvent() -> JournalReadingEvent? {
    guard progress?.isFinished == true || dateFinished != nil || finishedReadStatus(readStatus)
    else { return nil }
    return item.finishedProgressJournalEvent(
      sourceKey: "grimmory",
      occurredAtEpochMillis: toServerEpochMillisOrNull(dateFinished) ?? progress?
        .updatedAtEpochMillis ?? toServerEpochMillisOrNull(lastReadTime) ?? currentEpochMillis(),
      toPercent: progress?.percent ?? 1, toPage: progress?.page)
  }
}
extension GrimmoryNotebookEntryDto {
  fileprivate var reservedReview: Bool {
    type.map { caseInsensitiveCompare($0, "NOTE") == 0 } == true
      && (text.map { textEquals($0, GRIMMORY_UNIFIED_READER_REVIEW_TITLE) } == true
        || chapterTitle.map { textEquals($0, GRIMMORY_UNIFIED_READER_REVIEW_TITLE) } == true)
  }
  fileprivate var reviewTime: Int64? {
    toServerEpochMillisOrNull(updatedAt) ?? toServerEpochMillisOrNull(createdAt)
  }
}
extension Array where Element == GrimmoryNotebookEntryDto {
  fileprivate func firstReservedReviewNoteForBook(_ id: Int64?) -> GrimmoryNotebookEntryDto? {
    // Kotlin maxByOrNull keeps the first element in a tie.
    filter { $0.bookId == id && $0.reservedReview }.reduce(nil) { best, next in
      guard let best else { return next }
      return (next.reviewTime ?? 0) > (best.reviewTime ?? 0) ? next : best
    }
  }
  fileprivate func toReviewJournalEntries(_ items: ModelOrderedMap<Int64, ReadableItem>)
    -> [ItemJournalEntry]
  {
    var grouped = ModelOrderedMap<Int64?, [GrimmoryNotebookEntryDto]>()
    for note in self where note.reservedReview && nonblank(note.note) != nil {
      grouped[note.bookId, default: []].append(note)
    }
    return grouped.compactMap { bookId, notes in
      guard let bookId, let item = items[bookId],
        let note = notes.firstReservedReviewNoteForBook(bookId)
      else { return nil }
      let updated = note.reviewTime ?? currentEpochMillis()
      return ItemJournalEntry(
        itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
        itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
        rating: nil, reviewText: note.note ?? "", reviewedAtEpochMillis: updated,
        updatedAtEpochMillis: updated, remoteReviewNoteId: note.id.map(String.init),
        remoteUpdatedAtEpochMillis: updated, syncState: .CLEAN)
    }
  }
}
extension GrimmoryReadingSessionDto {
  fileprivate var sessionStart: Int64? { toServerEpochMillisOrNull(startTime ?? startTimeSnake) }
  fileprivate var sessionEnd: Int64? { toServerEpochMillisOrNull(endTime ?? endTimeSnake) }
  fileprivate var sessionCreated: Int64? { toServerEpochMillisOrNull(createdAt ?? createdAtSnake) }
  fileprivate var sessionDuration: Int64? {
    if let durationMillis, durationMillis > 0 { return durationMillis }
    return (durationSeconds ?? durationSecondsSnake).flatMap { $0 > 0 ? Int64($0) * 1000 : nil }
  }
  fileprivate var from: Double? {
    (startProgress ?? startProgressSnake).map { clamped(Double($0) / 100, 0, 1) }
  }
  fileprivate var to: Double? {
    (endProgress ?? endProgressSnake).map { clamped(Double($0) / 100, 0, 1) }
  }
}
extension Array where Element == GrimmoryReadingSessionDto {
  fileprivate func toJournalEvents(_ item: ReadableItem) -> [JournalReadingEvent] {
    compactMap { s in
      guard let at = s.sessionEnd ?? s.sessionStart ?? s.sessionCreated else { return nil }
      return JournalReadingEvent(
        id: "grimmory:session:\(s.id.map(String.init) ?? item.remoteId ?? "null"):\(at)",
        itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
        itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
        eventType: (s.to ?? 0) >= 0.995 ? .FINISHED : .CONTINUED, fromPercent: s.from,
        toPercent: s.to, fromPage: nil, toPage: nil, pageCount: item.pageCount,
        occurredAtEpochMillis: at, remoteEventId: s.id.map(String.init),
        remoteUpdatedAtEpochMillis: at, syncState: .CLEAN)
    }
  }
  fileprivate func toJournalSessions(_ item: ReadableItem) -> [JournalReadingSession] {
    compactMap { s in
      guard let start = s.sessionStart ?? s.sessionCreated,
        let end = s.sessionEnd ?? s.sessionDuration.map({ start &+ $0 })
      else { return nil }
      let low = Swift.min(start, end)
      let high = Swift.max(start, end)
      let duration = s.sessionDuration ?? (Swift.max(start, end) &- Swift.min(start, end))
      if duration <= 0 { return nil }
      return JournalReadingSession(
        id: "grimmory:session:\(s.id.map(String.init) ?? item.remoteId ?? "null"):\(low):\(high)",
        itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
        itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
        mediaType: item.journalMediaType(), startedAtEpochMillis: low, endedAtEpochMillis: high,
        durationMillis: duration,
        fromPercent: s.from, toPercent: s.to, fromPage: nil, toPage: nil, pageCount: item.pageCount,
        remoteSessionId: s.id.map(String.init), remoteUpdatedAtEpochMillis: high, syncState: .CLEAN)
    }
  }
}
