import CoreModel

public enum ReaderMemoryTrimMode: Hashable, Sendable { case DropPreviewsAndDistantPages, ClearAll }
public struct ReaderMemoryTrimRequest: Hashable, Sendable {
  public let mode: ReaderMemoryTrimMode
  public let retention: ReaderPageCacheRetention?
  public init(mode: ReaderMemoryTrimMode, retention: ReaderPageCacheRetention? = nil) {
    self.mode = mode
    self.retention = retention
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
    guard nonblank(item.id) != nil else {
      throw ComicReaderError.invalidArgument("itemId must not be blank")
    }
    self.item = item
    self.pageIds = pageIds
  }
}
