import CoreModel
import FeatureLibrary
import Synchronization

public final class LibraryShelvesStateComputer: Sendable {
  private struct Cache {
    var values: [LibraryShelvesStateCacheKey: LibraryShelvesState] = [:]
    var order: [LibraryShelvesStateCacheKey] = []
    var hits = 0
    mutating func get(_ key: LibraryShelvesStateCacheKey) -> LibraryShelvesState? {
      guard let result = values[key] else { return nil }
      order.removeAll { $0 == key }
      order.append(key)
      hits += 1
      return result
    }
    mutating func put(_ key: LibraryShelvesStateCacheKey, _ value: LibraryShelvesState) {
      values[key] = value
      order.removeAll { $0 == key }
      order.append(key)
      if order.count > SHELVES_STATE_CACHE_LIMIT { values.removeValue(forKey: order.removeFirst()) }
    }
  }
  private let cache = Mutex(Cache())
  private let seriesContinuationResolver: LibrarySeriesContinuationResolver
  public init(seriesContinuationResolver: LibrarySeriesContinuationResolver) {
    self.seriesContinuationResolver = seriesContinuationResolver
  }
  internal var stateCacheHits: Int { cache.withLock { $0.hits } }
  public func compute(_ input: LibraryShelvesInput) -> LibraryShelvesState {
    cache.withLock { cache in
      let start = LibraryShelvesPerfLog.startNanos()
      let key = LibraryShelvesStateCacheKey(input: input)
      if let value = cache.get(key) {
        LibraryShelvesPerfLog.logSince("shelves.compute HIT [\(input.selectedSource)]", start)
        return value
      }
      let items = input.items.filter { $0.sourceType == input.selectedSource }
      let reading = buildContinueReadingShelf(items: items, progressByItemId: input.progressByItemId)
      let next = buildNextInSeriesShelf(
        selectedSource: input.selectedSource, items: items, progressByItemId: input.progressByItemId)
      var shown = ModelStringSet(reading.lazy.map(\.item.id))
      for entry in next { shown.insert(entry.item.id) }
      let result = LibraryShelvesState(
        continueReading: reading, nextInSeries: next,
        recentlyFinished: buildRecentlyFinishedShelf(
          items: items, progressByItemId: input.progressByItemId),
        pile: libraryPileEntries(
          continueReading: reading, nextInSeries: next, progressByItemId: input.progressByItemId,
          seriesByItemId: seriesContinuationResolver.seriesOf(seedItemIds: shown, items: items)))
      cache.put(key, result)
      LibraryShelvesPerfLog.logSince(
        "shelves.compute MISS [\(input.selectedSource) items=\(items.count)]", start)
      return result
    }
  }
  private func buildContinueReadingShelf(
    items: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> [ContinueReadingShelfItem] {
    items.compactMap { item -> ContinueReadingShelfItem? in
      guard let progress = progressByItemId[item.id], Optional(progress).readingStatus() == .IN_PROGRESS
      else { return nil }
      return ContinueReadingShelfItem(item: item, progress: progress)
    }.sorted {
      if $0.progress.lastReadAtEpochMillis != $1.progress.lastReadAtEpochMillis {
        return $0.progress.lastReadAtEpochMillis > $1.progress.lastReadAtEpochMillis
      }
      // Java Float.compare places NaN above finite values.
      if $0.progress.fraction.isNaN { return !$1.progress.fraction.isNaN }
      if $1.progress.fraction.isNaN { return false }
      return $0.progress.fraction > $1.progress.fraction
    }
  }
  private func buildNextInSeriesShelf(
    selectedSource: SourceType, items: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> [NextInSeriesShelfItem] {
    let active = ModelStringSet(
      items.filter { $0.kind == .COMIC && progressByItemId[$0.id]?.hasActivity == true }.map(\.id))
    if active.isEmpty { return [] }
    let next = seriesContinuationResolver.nextUnstartedAfterForItems(
      seedItemIds: active, items: items, progressByItemId: progressByItemId)
    var groups = ModelStringMap<NextInSeriesShelfItem>()
    for current in items where current.kind == .COMIC {
      guard let progress = progressByItemId[current.id], progress.hasActivity,
        let item = next[current.id]
      else { continue }
      let entry = NextInSeriesShelfItem(
        item: item, currentItem: current, lastActivityAtEpochMillis: progress.lastReadAtEpochMillis)
      guard let key = entry.seriesGroupKey(selectedSource) else { continue }
      if let existing = groups[key],
        existing.lastActivityAtEpochMillis >= entry.lastActivityAtEpochMillis
      {
        continue
      }
      groups[key] = entry
    }
    return groups.values.sorted { $0.lastActivityAtEpochMillis > $1.lastActivityAtEpochMillis }
  }
  private func buildRecentlyFinishedShelf(
    items: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> [RecentlyFinishedShelfItem] {
    items.compactMap { item -> RecentlyFinishedShelfItem? in
      guard let progress = progressByItemId[item.id], Optional(progress).readingStatus() == .FINISHED,
        progress.lastReadAtEpochMillis > 0
      else { return nil }
      return RecentlyFinishedShelfItem(item: item, progress: progress)
    }.sorted { $0.progress.lastReadAtEpochMillis > $1.progress.lastReadAtEpochMillis }
  }
}
extension ItemProgressSummary {
  fileprivate var hasActivity: Bool { lastReadAtEpochMillis > 0 || fraction > 0 || isFinished }
}
extension NextInSeriesShelfItem {
  fileprivate func seriesGroupKey(_ source: SourceType) -> String? {
    source.profile.seriesGrouping != nil ? item.seriesGroupKey() : item.localSeriesGroupKey()
  }
}
extension ReadableItem {
  fileprivate func localSeriesGroupKey() -> String? {
    guard let series = comicMetadata?.series.map(trimmed), !series.isEmpty else { return nil }
    return "\(libraryId)::\(rootLower(series))"
  }
}
private let SHELVES_STATE_CACHE_LIMIT = 12
// Content equality replaces Kotlin IdentityBox as decided for Swift collection values.
private struct LibraryShelvesStateCacheKey: Hashable, Sendable {
  let input: LibraryShelvesInput
  func hash(into h: inout Hasher) {
    h.combine(input.selectedSource)
    h.combine(input.items.count)
    h.combine(input.progressByItemId.count)
  }
}
