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

  // Keep only the first twelve of a stable descending sort. Inserting after ties
  // preserves shelf order, and the work per entry never grows with the catalogue.
  var top: [LibraryPileEntry] = []
  for (_, entry) in entries {
    let place = top.firstIndex { $0.lastReadAtEpochMillis < entry.lastReadAtEpochMillis } ?? top.count
    guard place < libraryPileMost else { continue }
    if top.count == libraryPileMost { top.removeLast() }
    top.insert(entry, at: place)
  }
  return top.map { entry in
    guard let issues = seriesByItemId[entry.item.id] else { return entry }
    let read = issues.map { issue -> Float in
      let progress = progressByItemId[issue.id]
      return progress.readingStatus() == .FINISHED ? 1 : clamped(progress?.fraction ?? 0, 0, 1)
    }
    let index = issues.firstIndex { textEquals($0.id, entry.item.id) } ?? -1
    return entry.copy { $0.series = LibraryPileSeries(read: read, index: index) }
  }
}
