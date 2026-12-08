import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryJournalPullScope.kt.

func grimmoryJournalPullScope(
  entries: [GrimmoryBookCatalogEntry], storedEntries: [ItemJournalEntry]
) -> ModelStringSet? {
  let stored = ModelStringMap(storedEntries.map { ($0.itemId, $0) })
  let read = ModelStringSet(
    entries.filter { $0.shouldFetchReadingSessions() }.filter { entry in
      guard let old = stored[entry.item.id] else { return true }
      guard let readAt = entry.lastReadOrFinishedAtEpochMillis() else { return false }
      guard let keptAt = old.remoteUpdatedAtEpochMillis else { return true }
      return readAt > keptAt
    }.map { $0.item.id })
  let ratingChanged = entries.contains {
    stored[$0.item.id]?.rating != $0.personalRating.map { clamped($0, 1, 10) }
  }
  return !read.isEmpty || ratingChanged ? read : nil
}
