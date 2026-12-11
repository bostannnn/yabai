import CoreModel

public final class LibrarySeriesContinuationResolver: Sendable {
  public init() {}
  public func nextUnreadAfter(
    currentItem: ReadableItem, items: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> ReadableItem? {
    nextAfter(
      currentItem: currentItem, items: items, progress: progressByItemId, includeInProgress: true)
  }
  public func nextUnstartedAfter(
    currentItem: ReadableItem, items: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> ReadableItem? {
    nextAfter(
      currentItem: currentItem, items: items, progress: progressByItemId, includeInProgress: false)
  }
  public func nextUnstartedAfterByCurrentItem(
    items: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> ModelStringMap<ReadableItem> {
    nextAfterByCurrentItem(items: items, progress: progressByItemId, includeInProgress: false)
  }
  public func nextUnstartedAfterForItems(
    seedItemIds: ModelStringSet, items: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> ModelStringMap<ReadableItem> {
    if seedItemIds.isEmpty { return [:] }
    let keys = Set(items.filter { seedItemIds.contains($0.id) }.compactMap(seriesIssueGroupKey))
    if keys.isEmpty { return [:] }
    return ModelStringMap(
      nextAfterByCurrentItem(
        items: items.filter { seriesIssueGroupKey($0).map(keys.contains) == true },
        progress: progressByItemId, includeInProgress: false
      ).filter { seedItemIds.contains($0.key) }.map { ($0.key, $0.value) })
  }
  private func nextAfter(
    currentItem: ReadableItem, items: [ReadableItem], progress: ModelStringMap<ItemProgressSummary>,
    includeInProgress: Bool
  ) -> ReadableItem? {
    guard let key = seriesIssueGroupKey(currentItem) else { return nil }
    return nextAfterByCurrentItem(
      items: items.filter { seriesIssueGroupKey($0) == key }.sortedInCanonicalSeriesIssueOrder(),
      progress: progress, includeInProgress: includeInProgress)[currentItem.id]
  }
  private func nextAfterByCurrentItem(
    items: [ReadableItem], progress: ModelStringMap<ItemProgressSummary>, includeInProgress: Bool
  ) -> ModelStringMap<ReadableItem> {
    var groups = ModelOrderedMap<SeriesIssueGroupKey, [ReadableItem]>()
    for item in items {
      if let key = seriesIssueGroupKey(item) { groups[key, default: []].append(item) }
    }
    var result = ModelStringMap<ReadableItem>()
    for group in groups.values {
      var next: ReadableItem?
      for item in group.sortedInCanonicalSeriesIssueOrder().reversed() {
        if let next { result[item.id] = next }
        if let p = progress[item.id] {
          if !p.isComplete && includeInProgress { next = item }
        } else {
          next = item
        }
      }
    }
    return result
  }
}
private struct SeriesIssueGroupKey: Hashable, Sendable {
  let sourceType: SourceType
  let key: [UInt16]
}
private func seriesIssueGroupKey(_ item: ReadableItem) -> SeriesIssueGroupKey? {
  let key: String?
  switch item.sourceType {
  case .KAVITA: key = (item.sourceType == .KAVITA ? item.seriesGroupKey() : nil)
  case .STUMP: key = (item.sourceType == .STUMP ? item.seriesGroupKey() : nil)
  case .GRIMMORY, .LOCAL:
    key =
      item.kind == .COMIC
      ? item.comicMetadata?.series.flatMap { nonblank(trimmed($0)) }.map {
        "\(item.libraryId)::\(rootLower($0))"
      } : nil
  }
  return key.map { SeriesIssueGroupKey(sourceType: item.sourceType, key: textKey($0)) }
}
