import CoreModel

public enum ReaderMemoryPressure: Sendable { case appBackgrounded, memoryWarning }
public func readerMemoryTrimRequest(
  for pressure: ReaderMemoryPressure, retention: ReaderPageCacheRetention?
) -> ReaderMemoryTrimRequest {
  switch pressure {
  case .appBackgrounded: .dropPreviewsAndDistantPages(retention)
  case .memoryWarning: .ClearAll
  }
}
public func readerPageCacheRetentionFor(
  item: ReadableItem, pages: [ComicPageSpec], currentPageIndex: Int?, radius: Int = 1
) throws -> ReaderPageCacheRetention? {
  guard !pages.isEmpty else { return nil }
  let current = min(max(currentPageIndex ?? 0, 0), pages.count - 1)
  let ids = ModelStringSet(pages.filter { abs($0.pageIndex - current) <= radius }.map(\.id))
  return ids.isEmpty ? nil : try ReaderPageCacheRetention(item: item, pageIds: ids)
}
