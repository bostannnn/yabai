import CoreModel

public enum ReaderMemoryTrimMode: Hashable, Sendable { case DropPreviewsAndDistantPages, ClearAll }
public struct ReaderMemoryTrimRequest: Hashable, Sendable {
  public let mode: ReaderMemoryTrimMode
  public let retention: ReaderPageCacheRetention?
  public init(mode: ReaderMemoryTrimMode, retention: ReaderPageCacheRetention? = nil) {
    self.mode = mode; self.retention = retention
  }
  public static let ClearAll = Self(mode: .ClearAll)
  public static func dropPreviewsAndDistantPages(_ retention: ReaderPageCacheRetention?) -> Self {
    Self(mode: .DropPreviewsAndDistantPages, retention: retention)
  }
}
public struct ReaderPageCacheRetention: Hashable, Sendable {
  public let item: ReadableItem
  public let pageIds: ModelStringSet
  public var itemId: String { item.id }
  public init(item: ReadableItem, pageIds: ModelStringSet) throws {
    guard nonblank(item.id) != nil else { throw ComicReaderError.invalidArgument("itemId must not be blank") }
    self.item = item; self.pageIds = pageIds
  }
}
public enum ReaderMemoryPressure: Sendable { case appBackgrounded, memoryWarning }
public func readerMemoryTrimRequest(for pressure: ReaderMemoryPressure, retention: ReaderPageCacheRetention?) -> ReaderMemoryTrimRequest {
  switch pressure {
  case .appBackgrounded: .dropPreviewsAndDistantPages(retention)
  case .memoryWarning: .ClearAll
  }
}
public func readerPageCacheRetentionFor(item: ReadableItem, pages: [ComicPageSpec], currentPageIndex: Int?, radius: Int = 1) throws -> ReaderPageCacheRetention? {
  guard !pages.isEmpty else { return nil }
  let current = min(max(currentPageIndex ?? 0, 0), pages.count - 1)
  let ids = ModelStringSet(pages.filter { abs($0.pageIndex - current) <= radius }.map(\.id))
  return ids.isEmpty ? nil : try ReaderPageCacheRetention(item: item, pageIds: ids)
}
