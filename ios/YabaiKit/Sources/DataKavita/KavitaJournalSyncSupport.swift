import CoreModel
import CoreNetwork
// Port of KavitaJournalSyncSupport.kt.
import Foundation

/// `knownAtStart`: the books the journal knew when the sync began, minutes ago or before a renewed sign-in.
public func pullKavitaJournalCache(
  api: any KavitaApi, accessToken: String, libraries: [Library],
  entries: [KavitaChapterCatalogEntry], journalRepository: (any JournalRepository)?,
  knownAtStart: ModelStringSet = []
) async throws {
  guard let repository = journalRepository else { return }
  // The ids first: a book removed between the two reads then counts as removed.
  let known = knownAtStart.union(try await repository.getJournalItemIdsForSource(sourceType: .KAVITA))
  let start = try await repository.getCleanJournalEntriesForSource(sourceType: .KAVITA)
  let items = ModelOrderedMap(
    entries.compactMap { entry in
      entry.item.remoteId.flatMap(kotlinIntOrNull).map { ($0, entry.item) }
    })
  let reviews: [KavitaUserReviewDto]
  let preserveReviews: Bool
  do {
    let user = try await api.getCurrentUserId(accessToken: accessToken)
    reviews = try await api.getAllReviews(accessToken: accessToken, userId: user)
    preserveReviews = false
  } catch {
    try rethrowKavitaCancellationOrUnauthorized(error)
    reviews = []
    preserveReviews = true
  }
  let libraryIDs = ModelOrderedMap(
    libraries.compactMap { library in
      library.remoteId.flatMap(kotlinIntOrNull).map { ($0, library.id) }
    })
  var failed = ModelStringSet()
  var history: [KavitaReadingHistoryItemDto] = []
  for (remote, local) in libraryIDs {
    do {
      history += try await api.getReadingHistory(accessToken: accessToken, libraryId: remote)
    } catch {
      try rethrowKavitaCancellationOrUnauthorized(error)
      failed.insert(local)
    }
  }
  let events = historyEvents(history, items)
  let sessions = historySessions(history, items)
  let finished = ModelStringSet(events.filter { $0.eventType == .FINISHED }.map(\.itemId))
  let replacements: ModelStringSet? =
    failed.isEmpty
    ? nil : ModelStringSet(entries.map(\.item).filter { !failed.contains($0.libraryId) }.map(\.id))
  let progressEvents = entries.filter { replacements?.contains($0.item.id) ?? true }.compactMap(
    finishedProgressEvent
  ).filter { !finished.contains($0.itemId) }
  var likely = ModelOrderedSet(reviews.compactMap(\.chapterId))
  for session in history {
    for chapter in session.chapters ?? [] { if let id = chapter.chapterId { likely.insert(id) } }
  }
  let chapterByItem = ModelStringMap(items.map { ($0.value.id, $0.key) })
  for event in progressEvents { if let id = chapterByItem[event.itemId] { likely.insert(id) } }
  var ratings = ModelOrderedMap<Int, KavitaChapterDetailPlusDto>()
  var ratingFailed = false
  for id in likely {
    do {
      ratings[id] = try await api.getChapterDetailPlus(accessToken: accessToken, chapterId: id)
    } catch {
      try rethrowKavitaCancellationOrUnauthorized(error)
      ratingFailed = true
    }
  }
  let reviewEntries = try reviews.compactMap { review -> ItemJournalEntry? in
    guard let id = review.chapterId, let item = items[id] else { return nil }
    let parsed = parseYabaiJournalReviewBody(review.body ?? "")
    let date = toServerEpochMillisOrNull(review.createdUtc)
    return ItemJournalEntry(
      itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
      itemTitle: item.title,
      coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
      rating: try parsed.rating ?? review.rating.flatMap(internalRating),
      reviewText: parsed.reviewText, reviewedAtEpochMillis: date,
      updatedAtEpochMillis: date ?? currentEpochMillis(),
      remoteEntryId: review.id.map(String.init), remoteUpdatedAtEpochMillis: date, syncState: .CLEAN
    )
  }
  var merged = ModelStringMap(reviewEntries.map { ($0.itemId, $0) })
  for (id, detail) in ratings {
    guard detail.hasBeenRated == true, let rating = try detail.rating.flatMap(internalRating),
      let item = items[id]
    else { continue }
    if let existing = merged[item.id] {
      merged[item.id] = existing.copy { $0.rating = rating }
    } else {
      let now = currentEpochMillis()
      merged[item.id] = ItemJournalEntry(
        itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
        itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
        rating: rating, reviewText: "", reviewedAtEpochMillis: nil, updatedAtEpochMillis: now,
        remoteUpdatedAtEpochMillis: now, syncState: .CLEAN)
    }
  }
  try await JournalPull.$current.withValue(JournalPull(source: .KAVITA, clean: start, items: known)) {
    try await repository.replaceCleanSourceJournalCache(
      sourceType: .KAVITA, events: events + progressEvents, entries: merged.values,
      sessions: sessions, preserveReviewFieldsWhenIncomingBlank: preserveReviews,
      preserveRatingWhenIncomingBlank: preserveReviews || ratingFailed,
      preserveReadingEventsWhenIncomingIncomplete: !failed.isEmpty,
      preserveReadingSessionsWhenIncomingIncomplete: !failed.isEmpty,
      readingEventReplacementItemIds: replacements, readingSessionReplacementItemIds: replacements,
      journalEntryReplacementItemIds: nil,
      preserveRatingOnlyEntriesWhenIncomingMissing: true,
      ratingOnlyPreservationExcludedItemIds: ModelStringSet(ratings.keys.compactMap { items[$0]?.id })
    )
  }
}

// One Kavita server per journal. The catalog and background paths share the repository
// even when the API client, address or access token changes.
private let uploadingJournals = CurrentValueFlow<Set<ObjectIdentifier>>([])

@discardableResult public func pushDirtyKavitaJournalEntries(
  api: any KavitaApi, accessToken: String, entries: [ReadableItem],
  journalRepository: (any JournalRepository)?, itemsAreWholeCatalog: Bool,
  pushJournalEntries: Bool = true
) async throws -> [any Error] {
  guard let repository = journalRepository, pushJournalEntries else { return [] }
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
  for entry in try await repository.getDirtyJournalEntriesForSource(sourceType: .KAVITA) {
    guard let item = items[entry.itemId] else {
      if itemsAreWholeCatalog {
        try await repository.settleJournalEntry(uploaded: entry, syncState: .CLEAN, note: .unchanged)
      }
      continue
    }
    // Keep repository writes outside the caught API block, as Kotlin's Result.onSuccess does.
    do {
      guard let chapter = item.remoteId.flatMap(kotlinIntOrNull) else {
        throw KavitaError("Kavita journal entry \(entry.itemId) has no numeric chapter id")
      }
      let info = try await api.getChapterInfo(accessToken: accessToken, chapterId: String(chapter))
      guard let series = info.seriesId else {
        throw KavitaError("Kavita chapter \(chapter) has no series id")
      }
      let parsed = parseYabaiJournalReviewBody(entry.reviewText)
      let rating = entry.rating ?? parsed.rating
      let remoteRating = rating.map { Float(clamped($0, 1, 10)) / 2 } ?? 0
      if nonblank(parsed.reviewText) == nil {
        if rating == nil {
          try await api.updateChapterRating(
            accessToken: accessToken, seriesId: series, chapterId: chapter, rating: 0)
          if entry.remoteEntryId != nil {
            try await api.deleteChapterReview(accessToken: accessToken, chapterId: chapter)
          }
        } else {
          if entry.remoteEntryId != nil {
            try await api.deleteChapterReview(accessToken: accessToken, chapterId: chapter)
          }
          try await api.updateChapterRating(
            accessToken: accessToken, seriesId: series, chapterId: chapter, rating: remoteRating)
        }
      } else {
        try await api.updateChapterRating(
          accessToken: accessToken, seriesId: series, chapterId: chapter, rating: remoteRating)
        _ = try await api.updateChapterReview(
          accessToken: accessToken, seriesId: series, chapterId: chapter, body: parsed.reviewText)
      }
    } catch {
      try rethrowKavitaCancellationOrUnauthorized(error)
      if isRetryableNetworkFailure(error) { throw error }
      failures.append(error)
      try await repository.settleJournalEntry(uploaded: entry, syncState: .FAILED, note: .unchanged)
      continue
    }
    // Finish the accepted upload's write under the lock before propagating cancellation.
    try await Task {
      try await repository.settleJournalEntry(uploaded: entry, syncState: .CLEAN, note: .unchanged)
    }.value
    try Task.checkCancellation()
  }
  return failures
}
private func internalRating(_ value: Float) throws -> Int? {
  if value <= 0 { return nil }
  if value.isNaN { throw KavitaError("Cannot round NaN value.") }
  return clamped(Int(floor(clamped(value, 0, 5) * 2 + 0.5)), 1, 10)
}
private func pagePercent(_ page: Int?, _ count: Int?) -> Double? {
  guard let page, let count, count > 0 else { return nil }
  return Double(page) / Double(count)
}
private func historyEvents(
  _ history: [KavitaReadingHistoryItemDto], _ items: ModelOrderedMap<Int, ReadableItem>
) -> [JournalReadingEvent] {
  history.flatMap { session in
    (session.chapters ?? []).compactMap { chapter in
      guard let chapterId = chapter.chapterId, let item = items[chapterId],
        let at = toServerEpochMillisOrNull(chapter.endTimeUtc) ?? toServerEpochMillisOrNull(
          chapter.startTimeUtc)
          ?? toServerEpochMillisOrNull(session.endTimeUtc)
          ?? toServerEpochMillisOrNull(session.startTimeUtc)
      else { return nil }
      return JournalReadingEvent(
        id: "kavita:\(session.sessionId ?? 0):\(chapterId):\(at)", itemId: item.id,
        sourceType: item.sourceType,
        libraryId: item.libraryId, itemTitle: item.title, coverUrl: item.coverUrl,
        itemKind: item.kind, format: item.format,
        eventType: chapter.completed == true ? .FINISHED : .CONTINUED,
        fromPercent: pagePercent(chapter.startPage, chapter.totalPages),
        toPercent: pagePercent(chapter.endPage, chapter.totalPages), fromPage: chapter.startPage,
        toPage: chapter.endPage,
        pageCount: chapter.totalPages ?? item.pageCount, occurredAtEpochMillis: at,
        remoteEventId: session.sessionId.map(String.init),
        remoteUpdatedAtEpochMillis: at, syncState: .CLEAN)
    }
  }
}
private func historySessions(
  _ history: [KavitaReadingHistoryItemDto], _ items: ModelOrderedMap<Int, ReadableItem>
) -> [JournalReadingSession] {
  history.flatMap { session in
    (session.chapters ?? []).compactMap { chapter in
      guard let chapterId = chapter.chapterId, let item = items[chapterId],
        let start = toServerEpochMillisOrNull(chapter.startTimeUtc)
          ?? toServerEpochMillisOrNull(session.startTimeUtc)
      else { return nil }
      let duration = (chapter.durationSeconds ?? session.durationSeconds).flatMap {
        $0 > 0 ? Int64($0) * 1000 : nil
      }
      guard
        let end = toServerEpochMillisOrNull(chapter.endTimeUtc) ?? duration.map({ start &+ $0 })
          ?? toServerEpochMillisOrNull(session.endTimeUtc)
      else { return nil }
      let safeStart = min(start, end)
      let safeEnd = max(start, end)
      let safeDuration = duration ?? (max(start, end) &- min(start, end))
      if safeDuration <= 0 { return nil }
      let count = chapter.totalPages ?? session.totalPages ?? item.pageCount
      return JournalReadingSession(
        id: "kavita:session:\(session.sessionId ?? 0):\(chapterId):\(safeStart):\(safeEnd)",
        itemId: item.id,
        sourceType: item.sourceType, libraryId: item.libraryId, itemTitle: item.title,
        coverUrl: item.coverUrl, itemKind: item.kind,
        format: item.format, mediaType: item.journalMediaType(), startedAtEpochMillis: safeStart,
        endedAtEpochMillis: safeEnd,
        durationMillis: safeDuration, fromPercent: pagePercent(chapter.startPage, count),
        toPercent: pagePercent(chapter.endPage, count),
        fromPage: chapter.startPage, toPage: chapter.endPage, pageCount: count,
        remoteSessionId: session.sessionId.map(String.init),
        remoteUpdatedAtEpochMillis: safeEnd, syncState: .CLEAN)
    }
  }
}
private func finishedProgressEvent(_ entry: KavitaChapterCatalogEntry) -> JournalReadingEvent? {
  guard let progress = entry.progress, progress.isFinished else { return nil }
  let count = entry.item.pageCount.flatMap { $0 > 0 ? $0 : nil }
  return entry.item.finishedProgressJournalEvent(
    sourceKey: "kavita",
    occurredAtEpochMillis: progress.updatedAtEpochMillis ?? currentEpochMillis(),
    toPercent: progress.percent ?? pagePercent(progress.page, count) ?? 1, toPage: progress.page)
}
private struct ParsedKavitaReviewBody {
  let reviewText: String
  let rating: Int?
}
private func parseYabaiJournalReviewBody(_ body: String) -> ParsedKavitaReviewBody {
  guard
    let regex = try? NSRegularExpression(
      pattern: "(?m)^[ \\t\\n\\x0B\\f\\r]*YABAI_JOURNAL:(\\{[^\\r\\n]*\\})[ \\t\\n\\x0B\\f\\r]*$"),
    let match = regex.matches(in: body, range: NSRange(location: 0, length: body.utf16.count)).last
  else {
    return ParsedKavitaReviewBody(reviewText: trimmed(body), rating: nil)
  }
  let ns = body as NSString
  let marker = ns.substring(with: match.range(at: 1))
  let metadata = try? LenientJson.decoder().decode(
    [String: KavitaJSON].self, from: Data(marker.utf8))
  let rating = metadata?["rating"]?.primitiveContent.flatMap(kotlinIntOrNull).map {
    clamped($0, 1, 10)
  }
  let text = ns.replacingCharacters(in: match.range, with: "").replacingOccurrences(
    of: "\r\n", with: "\n", options: .literal
  ).replacingOccurrences(of: "\r", with: "\n", options: .literal)
  return ParsedKavitaReviewBody(reviewText: trimmed(text), rating: rating)
}
