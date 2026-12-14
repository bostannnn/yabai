import CoreModel
import FeatureLibrary

internal struct LibraryShelfBrowserEntry: Hashable, Sendable {
  let item: ReadableItem
  let title: String
  let supportingText: String
  let trailingText: String
  let progressFraction: Float?
  let isRead: Bool
  let activityAtEpochMillis: Int64
  let originalIndex: Int
  static func == (a: Self, b: Self) -> Bool {
    a.item == b.item && textEquals(a.title, b.title)
      && textEquals(a.supportingText, b.supportingText)
      && textEquals(a.trailingText, b.trailingText)
      && a.progressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
        == b.progressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
      && a.isRead == b.isRead && a.activityAtEpochMillis == b.activityAtEpochMillis
      && a.originalIndex == b.originalIndex
  }
  func hash(into h: inout Hasher) {
    h.combine(item)
    h.combine(textKey(title))
    h.combine(textKey(supportingText))
    h.combine(textKey(trailingText))
    h.combine(progressFraction.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern })
    h.combine(isRead)
    h.combine(activityAtEpochMillis)
    h.combine(originalIndex)
  }
}
internal enum ShelfBrowserSortMode: String, CaseIterable, Hashable, Sendable {
  case ShelfOrder, RecentActivity, Progress, Title, Series, Author, DateAdded
  func label(_ kind: LibraryShelfBrowserKind) -> String {
    switch self {
    case .ShelfOrder:
      switch kind {
      case .ContinueReading: "Last read"
      case .NextInSeries: "Shelf order"
      case .RecentlyFinished: "Recently finished"
      }
    case .RecentActivity: "Recent activity"
    case .Progress: "Progress"
    case .Title: "Title"
    case .Series: "Series"
    case .Author: "Author"
    case .DateAdded: "Date added"
    }
  }
}
extension LibraryShelfBrowserState {
  internal func browserEntries(nowEpochMillis: Int64) throws -> [LibraryShelfBrowserEntry] {
    switch self {
    case .ContinueReading(let items):
      try items.enumerated().map { index, shelf in
        try LibraryShelfBrowserEntry(
          item: shelf.item, title: shelf.item.libraryPrimaryText(),
          supportingText: shelf.tileSupportingText(), trailingText: shelf.tileMetaText(),
          progressFraction: shelf.progress.tileBarFraction, isRead: false,
          activityAtEpochMillis: shelf.progress.lastReadAtEpochMillis, originalIndex: index)
      }
    case .NextInSeries(let items):
      items.enumerated().map { index, shelf in
        LibraryShelfBrowserEntry(
          item: shelf.item, title: shelf.item.libraryPrimaryText(),
          supportingText: shelf.tileSupportingText(), trailingText: shelf.tileMetaText(),
          progressFraction: nil, isRead: false,
          activityAtEpochMillis: shelf.lastActivityAtEpochMillis, originalIndex: index)
      }
    case .RecentlyFinished(let items):
      items.enumerated().map { index, shelf in
        LibraryShelfBrowserEntry(
          item: shelf.item, title: shelf.item.libraryPrimaryText(),
          supportingText: shelf.tileSupportingText(),
          trailingText: shelf.tileMetaText(nowEpochMillis: nowEpochMillis), progressFraction: nil,
          isRead: true, activityAtEpochMillis: shelf.progress.lastReadAtEpochMillis,
          originalIndex: index)
      }
    }
  }
}
extension Array where Element == LibraryShelfBrowserEntry {
  internal func searchedBy(_ query: String) -> Self {
    if trimmed(query).isEmpty { return self }
    let byId = ModelStringMap(map { ($0.item.id, $0) })
    return applyLibrarySearch(items: map(\.item), query: query).compactMap { byId[$0.id] }
  }
  internal func sortedFor(_ mode: ShelfBrowserSortMode) -> Self {
    if mode == .ShelfOrder { return self }
    return sorted { a, b in
      func titleCompare() -> Int { caseInsensitiveCompare(a.title, b.title) }
      var comparison = 0
      func descending<T: Comparable>(_ a: T, _ b: T) -> Int { a == b ? 0 : a > b ? -1 : 1 }
      switch mode {
      case .ShelfOrder: return false
      case .RecentActivity:
        comparison = descending(a.activityAtEpochMillis, b.activityAtEpochMillis)
      case .Progress:
        let left = a.progressFraction ?? -1
        let right = b.progressFraction ?? -1
        comparison = left.isNaN ? (right.isNaN ? 0 : -1) : right.isNaN ? 1 : descending(left, right)
        if comparison == 0 {
          comparison = descending(a.activityAtEpochMillis, b.activityAtEpochMillis)
        }
      case .Title:
        comparison = titleCompare()
        if comparison == 0 { comparison = caseInsensitiveCompare(a.item.title, b.item.title) }
      case .Series:
        comparison = caseInsensitiveCompare(
          a.item.facetMetadata().series.first ?? "", b.item.facetMetadata().series.first ?? "")
        if comparison == 0 { comparison = titleCompare() }
      case .Author:
        let am = a.item.facetMetadata()
        let bm = b.item.facetMetadata()
        comparison = caseInsensitiveCompare(
          am.authors.first ?? am.writers.first ?? "", bm.authors.first ?? bm.writers.first ?? "")
        if comparison == 0 { comparison = titleCompare() }
      case .DateAdded:
        comparison = descending(
          a.item.addedAtEpochMillis ?? Int64.min, b.item.addedAtEpochMillis ?? Int64.min)
      }
      return comparison == 0 ? a.originalIndex < b.originalIndex : comparison < 0
    }
  }
}
internal func shelfBrowserSortModes(kind: LibraryShelfBrowserKind, items: [ReadableItem])
  -> [ShelfBrowserSortMode]
{
  var result: [ShelfBrowserSortMode] = [.ShelfOrder, .RecentActivity]
  if kind == .ContinueReading { result.append(.Progress) }
  result.append(.Title)
  if items.contains(where: { !$0.facetMetadata().series.isEmpty }) { result.append(.Series) }
  if items.contains(where: {
    !$0.facetMetadata().authors.isEmpty || !$0.facetMetadata().writers.isEmpty
  }) {
    result.append(.Author)
  }
  if items.contains(where: { $0.addedAtEpochMillis != nil }) { result.append(.DateAdded) }
  return result
}
