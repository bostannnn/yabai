import AppCore
import CoreModel
import DataKavita
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation

public protocol KavitaCoverDataSource: RemoteCoverDataSource {}
extension KavitaCoverDataSource {
  public var usesRemoteDisplayFallback: Bool { false }
}

public final class KavitaCoverRepository: KavitaCoverDataSource {
  public let sourceType = SourceType.KAVITA
  private let repository: SourceCoverRepository<Driver>

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore,
    coverCacheResolver: RemoteCoverCacheResolver
  ) {
    repository = SourceCoverRepository(
      sourceType: .KAVITA, storage: kavitaCoverStorage,
      credentialStore: kavitaCredentialStore.sessionStore,
      createApi: { kavitaApiFactory.create(baseUrl: $0) }, coverCacheResolver: coverCacheResolver,
      driver: Driver(
        runner: KavitaStoredSessionRequestRunner(
          credentialStore: kavitaCredentialStore.sessionStore)),
      usesRemoteDisplayFallback: false)
  }

  public func indexedCoverURL(item: ReadableItem, variant: LibraryCoverImageVariant) -> URL? {
    repository.indexedCoverURL(item: item, variant: variant)
  }
  public func cachedCover(item: ReadableItem, variant: LibraryCoverImageVariant)
    -> CachedRemoteCover?
  {
    repository.cachedCover(item: item, variant: variant)
  }
  public func getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant) async throws
    -> URL?
  {
    try await repository.getCoverUri(item: item, variant: variant)
  }
  public func warmCacheIndexes() async throws { try await repository.warmCacheIndexes() }
  public func clearCachedCovers() async throws { try await repository.clearCachedCovers() }

  private struct Driver: SourceCoverDriver {
    let runner: KavitaStoredSessionRequestRunner
    func coverCacheFileName(item: ReadableItem) -> String {
      item.remoteCacheFileName(extension: "cover")
    }
    func legacyCoverCacheFileNames(item: ReadableItem, session: KavitaStoredSession?) -> [String] {
      item.remoteLegacyCacheFileNames(extension: "cover", session: session)
    }
    func downloadCover(api: any KavitaApi, session: KavitaStoredSession, item: ReadableItem)
      async throws -> Data
    {
      try await runner.run(api: api, session: session) { token, key in
        guard
          let url = nonblank(
            rewriteRemoteAssetUrlForActiveServer(url: item.coverUrl, session: session))
        else { throw KavitaError("Unable to resolve Kavita cover URL.") }
        return try await api.downloadCover(accessToken: token, coverUrl: url, apiKey: key)
      }
    }
  }
}
