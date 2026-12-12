import DataRepository

@MainActor public struct RemoteSourceConnectionControllerFactory {
  private let remoteCoverController: RemoteCoverController
  private let sourceSyncTimes: SourceSyncTimeStore
  private let libraryLists: RemoteSourceLibraryLists

  public init(
    remoteCoverController: RemoteCoverController, sourceSyncTimes: SourceSyncTimeStore,
    remoteLibraryCacheStore: any RemoteLibraryCacheStore,
    comicPageSourceCacheController: any ComicPageSourceCacheController
  ) {
    self.remoteCoverController = remoteCoverController
    self.sourceSyncTimes = sourceSyncTimes
    libraryLists = RemoteSourceLibraryLists(
      libraryCacheStore: remoteLibraryCacheStore, pageCacheController: comicPageSourceCacheController)
  }

  public func create(_ source: any RemoteSource) -> RemoteSourceConnectionController {
    RemoteSourceConnectionController(
      remoteSource: source, remoteCoverController: remoteCoverController,
      sourceSyncTimes: sourceSyncTimes, libraryLists: libraryLists)
  }
}
