import CoreModel
import FeatureLibrary

func libraryPileEntries(
  continueReading: [ContinueReadingShelfItem], nextInSeries: [NextInSeriesShelfItem],
  progressByItemId: ModelStringMap<ItemProgressSummary>,
  seriesByItemId: ModelStringMap<[ReadableItem]>
) -> [LibraryPileEntry] {
  func keyOf(_ item: ReadableItem) -> String { seriesByItemId[item.id]?.first?.id ?? item.id }
  var entries = ModelStringMap<LibraryPileEntry>()
  for shelf in continueReading {
    let key = keyOf(shelf.item)
    guard entries[key] == nil else { continue }
    entries[key] = LibraryPileEntry(
      item: shelf.item, progress: shelf.progress,
      lastReadAtEpochMillis: shelf.progress.lastReadAtEpochMillis)
  }
  for shelf in nextInSeries {
    let key = keyOf(shelf.item)
    if var reading = entries[key] {
      reading.lastReadAtEpochMillis = max(reading.lastReadAtEpochMillis, shelf.lastActivityAtEpochMillis)
      entries[key] = reading
    } else {
      entries[key] = LibraryPileEntry(
        item: shelf.item, progress: progressByItemId[shelf.item.id],
        lastReadAtEpochMillis: shelf.lastActivityAtEpochMillis)
    }
  }

  // Skip opened-only series before taking twelve. Each series has a single candidate.
  let ordered = entries.values.sorted { $0.lastReadAtEpochMillis > $1.lastReadAtEpochMillis }
  func resolved(_ entry: LibraryPileEntry) -> LibraryPileEntry? {
    guard let issues = seriesByItemId[entry.item.id] else { return entry }
    guard issues.contains(where: { progressByItemId[$0.id].readingStatus() != .NOT_STARTED }),
      let front = librarySeriesFront(issues: issues, progressByItemId: progressByItemId),
      let index = issues.firstIndex(where: { textEquals($0.id, front.id) }) else { return nil }
    let read = issues.map { issue -> Float in
      let progress = progressByItemId[issue.id]
      return progress.readingStatus() == .FINISHED ? 1 : clamped(progress?.fraction ?? 0, 0, 1)
    }
    return LibraryPileEntry(item: front, progress: progressByItemId[front.id],
                            lastReadAtEpochMillis: entry.lastReadAtEpochMillis,
                            series: .init(read: read, index: index))
  }
  var result = [LibraryPileEntry]()
  for entry in ordered {
    if let book = resolved(entry) { result.append(book) }
    if result.count == libraryPileMost { break }
  }
  return result
}
