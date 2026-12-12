import CoreModel
import DataRepository

/// The part of the page cache contract used at sign-in and sync. The composite owns it in slice 36.
public protocol ComicPageSourceCacheController: Sendable {
  func clearSourcePageCache(sourceType: SourceType)
}

public struct RemoteSourceLibraryLists: Sendable {
  public let libraryCacheStore: any RemoteLibraryCacheStore
  public let pageCacheController: any ComicPageSourceCacheController

  public init(
    libraryCacheStore: any RemoteLibraryCacheStore,
    pageCacheController: any ComicPageSourceCacheController
  ) {
    self.libraryCacheStore = libraryCacheStore
    self.pageCacheController = pageCacheController
  }
}
