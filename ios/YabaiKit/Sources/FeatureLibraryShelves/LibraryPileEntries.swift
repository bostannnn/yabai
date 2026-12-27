import CoreModel
import FeatureLibrary

func libraryPileEntries(
  continueReading: [ContinueReadingShelfItem],
  progressByItemId: ModelStringMap<ItemProgressSummary>,
  seriesByItemId: ModelStringMap<[ReadableItem]>
) -> [LibraryPileEntry] {
  var candidates: [(LibraryPileEntry, [ReadableItem]?)] = []
  for shelf in continueReading where seriesByItemId[shelf.item.id] == nil {
    candidates.append((LibraryPileEntry(item: shelf.item, progress: shelf.progress,
      lastReadAtEpochMillis: shelf.progress.lastReadAtEpochMillis), nil))
  }
  // An issue left on page one can be absent from both shelves.
  var seen = ModelStringSet()
  for issues in seriesByItemId.values {
    guard let first = issues.first, !seen.contains(first.id) else { continue }
    seen.insert(first.id)
    guard let front = librarySeriesNextIssue(issues: issues, progressByItemId: progressByItemId)?.item
    else { continue }
    let latest = issues.lazy.map { progressByItemId[$0.id]?.lastReadAtEpochMillis ?? 0 }.max() ?? 0
    candidates.append((LibraryPileEntry(item: front, progress: progressByItemId[front.id],
      lastReadAtEpochMillis: latest), issues))
  }
  candidates.sort { $0.0.lastReadAtEpochMillis > $1.0.lastReadAtEpochMillis }
  return candidates.prefix(libraryPileMost).map { entry, issues in
    guard let issues, let index = issues.firstIndex(where: { textEquals($0.id, entry.item.id) })
    else { return entry }
    let read = issues.map { issue -> Float in
      let progress = progressByItemId[issue.id]
      return progress.readingStatus() == .FINISHED ? 1 : clamped(progress?.fraction ?? 0, 0, 1)
    }
    return LibraryPileEntry(item: entry.item, progress: entry.progress,
      lastReadAtEpochMillis: entry.lastReadAtEpochMillis, series: .init(read: read, index: index))
  }
}
