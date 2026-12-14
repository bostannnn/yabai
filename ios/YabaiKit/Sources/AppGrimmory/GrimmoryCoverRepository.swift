import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation

public protocol GrimmoryCoverDataSource: RemoteCoverDataSource {}
extension GrimmoryCoverDataSource {
  public var usesRemoteDisplayFallback: Bool { false }
}

public final class GrimmoryCoverRepository: GrimmoryCoverDataSource {
  public let sourceType = SourceType.GRIMMORY
  private let repository: SourceCoverRepository<Driver>

  public init(
    grimmoryApiFactory: any GrimmoryApiFactory,
    grimmoryCredentialStore: any GrimmoryCredentialStore,
    coverCacheResolver: RemoteCoverCacheResolver
  ) {
    repository = SourceCoverRepository(
      sourceType: .GRIMMORY, storage: grimmoryCoverStorage,
      credentialStore: grimmoryCredentialStore.sessionStore,
      createApi: { grimmoryApiFactory.create(baseUrl: $0) }, coverCacheResolver: coverCacheResolver,
      driver: Driver(
        runner: GrimmoryStoredSessionRequestRunner(
          credentialStore: grimmoryCredentialStore.sessionStore)),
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
    let runner: GrimmoryStoredSessionRequestRunner
    func coverCacheFileName(item: ReadableItem) -> String {
      item.grimmoryCacheFileName(extension: "cover")
    }
    func legacyCoverCacheFileNames(item: ReadableItem, session: GrimmoryStoredSession?) -> [String]
    {
      item.grimmoryLegacyCacheFileNames(extension: "cover", session: session)
    }
    func downloadCover(api: any GrimmoryApi, session: GrimmoryStoredSession, item: ReadableItem)
      async throws -> Data
    {
      try await runner.run(api: api, session: session) { token in
        guard let id = item.remoteId else {
          throw GrimmoryError("Unable to resolve Grimmory book id.")
        }
        return try await api.downloadBookCover(
          accessToken: token, bookId: id, coverUrl: item.coverUrl)
      }
    }
  }
}
