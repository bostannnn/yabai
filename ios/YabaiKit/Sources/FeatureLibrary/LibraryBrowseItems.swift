import CoreModel
import Foundation

public func buildVisibleLibraryItems(
  sourceItems: [ReadableItem], filterState: LibraryFilterState, searchQuery: String,
  sortMode: LibrarySortMode, sortReversed: Bool = false, downloadedRemoteItemIds: ModelStringSet = [],
  lastReadAtEpochMillisByItemId: ModelStringMap<Int64> = [:],
  readingStatusByItemId: ModelStringMap<LibraryReadingStatus> = [:],
  pageCountByItemId: ModelStringMap<Int> = [:], forceSeriesIssueOrder: Bool = false,
  preserveInputOrder: Bool = false
) -> [ReadableItem] {
  let filtered = applyLibraryFilters(
    items: sourceItems, filters: filterState, downloadedRemoteItemIds: downloadedRemoteItemIds,
    readingStatusProvider: { readingStatusByItemId[$0.id] },
    pageCountProvider: { pageCountByItemId[$0.id] ?? $0.libraryPageCount() })
  let comparator: LibraryItemComparator? =
    nonblank(searchQuery) != nil && forceSeriesIssueOrder
    ? { canonicalSeriesIssueComparator($0, $1) } : nil
  let searched = applyLibrarySearch(
    items: filtered, query: searchQuery, tieBreaker: comparator,
    preserveInputOrder: preserveInputOrder)
  if nonblank(searchQuery) != nil || preserveInputOrder { return searched }
  if forceSeriesIssueOrder { return searched.sortedInCanonicalSeriesIssueOrder() }
  return applyLibrarySort(
    items: searched, sortMode: sortMode, reversed: sortReversed,
    lastReadAtEpochMillisByItemId: lastReadAtEpochMillisByItemId,
    pageCountOf: { pageCountByItemId[$0.id] ?? $0.libraryPageCount() })
}
extension Array where Element == ReadableItem {
  public func sortedInCanonicalSeriesIssueOrder() -> [ReadableItem] {
    sorted { canonicalSeriesIssueComparator($0, $1) < 0 }
  }
}
func canonicalSeriesIssueComparator(_ left: ReadableItem, _ right: ReadableItem) -> Int {
  for (a, b) in [
    (seriesIssueOrderKey(left), seriesIssueOrderKey(right)), (left.title, right.title),
    (left.comicMetadata?.issueTitle, right.comicMetadata?.issueTitle),
  ] {
    let result = compareNaturalStrings(a, b)
    if result != 0 { return result }
  }
  return 0
}
private func seriesIssueOrderKey(_ item: ReadableItem) -> String {
  let key = [item.comicMetadata?.volume, item.comicMetadata?.issueNumber].compactMap {
    $0.map(trimmed)
  }.filter { !$0.isEmpty }.joined(separator: " ")
  return nonblank(key) ?? item.comicMetadata?.issueTitle.flatMap { nonblank(trimmed($0)) }
    ?? trimmed(item.title)
}
private func compareNaturalStrings(_ left: String?, _ right: String?) -> Int {
  let a = trimmed(left ?? "")
  let b = trimmed(right ?? "")
  if textEquals(a, b) { return 0 }
  if a.isEmpty { return 1 }
  if b.isEmpty { return -1 }
  let x = naturalSortTokens(a)
  let y = naturalSortTokens(b)
  for (l, r) in zip(x, y) {
    let result: Int
    switch (l, r) {
    case (.number(let a), .number(let b)): result = compareNumbers(a, b)
    case (.number, .text): result = -1
    case (.text, .number): result = 1
    case (.text(let a), .text(let b)): result = caseInsensitiveCompare(a, b)
    }
    if result != 0 { return result }
  }
  return x.count == y.count ? 0 : x.count < y.count ? -1 : 1
}
private enum NaturalSortToken {
  case text(String)
  case number(String)
}
private func naturalSortTokens(_ value: String) -> [NaturalSortToken] {
  let lower = rootLower(value)
  guard let regex = try? NSRegularExpression(pattern: #"[0-9]+(?:\.[0-9]+)?|[^0-9]+"#) else {
    return []
  }
  return regex.matches(in: lower, range: NSRange(location: 0, length: lower.utf16.count)).map {
    let token = (lower as NSString).substring(with: $0.range)
    return token.utf8.first.map { (48...57).contains($0) } == true ? .number(token) : .text(token)
  }
}
// Tokens are unsigned decimal literals. Compare their digits exactly, without Decimal's precision limit.
private func compareNumbers(_ left: String, _ right: String) -> Int {
  func parts(_ value: String) -> (String, String) {
    let split = value.split(separator: ".", omittingEmptySubsequences: false)
    let whole = String((split.first ?? "").drop { $0 == "0" })
    let fraction = split.count > 1 ? String(split[1]) : ""
    return (whole, fraction)
  }
  let a = parts(left)
  let b = parts(right)
  if a.0.count != b.0.count { return a.0.count < b.0.count ? -1 : 1 }
  if !textEquals(a.0, b.0) { return textLess(a.0, b.0) ? -1 : 1 }
  let length = max(a.1.count, b.1.count)
  let x = a.1 + String(repeating: "0", count: length - a.1.count)
  let y = b.1 + String(repeating: "0", count: length - b.1.count)
  return textEquals(x, y) ? 0 : textLess(x, y) ? -1 : 1
}
