import CoreModel
import DataRepository
import FeatureReaderComics

/// Shared by source lifecycle actions and reader memory pressure handling.
public protocol ComicPageSourceCacheController: Sendable {
  func clearSourcePageCache(sourceType: SourceType)
  func trimReaderMemoryCaches(request: ReaderMemoryTrimRequest) async throws
  func clearReaderMemoryCaches() async throws
}

extension ComicPageSourceCacheController {
  public func trimReaderMemoryCaches(request: ReaderMemoryTrimRequest) async throws {
    if request.mode == .ClearAll { try await clearReaderMemoryCaches() }
  }
  // Kotlin's Unit default needs neither suspension nor an error channel. The async throwing
  // requirement above retains dynamic dispatch for controllers that actually own reader caches.
  public func clearReaderMemoryCaches() {}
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
