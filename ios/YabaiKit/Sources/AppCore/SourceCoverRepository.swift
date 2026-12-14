import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation

public protocol SourceCoverDriver: Sendable {
  associatedtype Session: AddressedSession
  associatedtype Api: Sendable
  func coverCacheFileName(item: ReadableItem) -> String
  func legacyCoverCacheFileNames(item: ReadableItem, session: Session?) -> [String]
  func downloadCover(api: Api, session: Session, item: ReadableItem) async throws -> Data
}

extension SourceType {
  var coverSourceName: String {
    let lower = rootLower(rawValue)
    return rootUpper(String(lower.prefix(1))) + lower.dropFirst()
  }
}

private struct MissingCoverSession: LocalizedError {
  let source: SourceType
  var errorDescription: String? {
    "Connect to the active \(source.coverSourceName) server before loading remote covers."
  }
}

public final class SourceCoverRepository<Driver: SourceCoverDriver>: RemoteCoverDataSource {
  public let sourceType: SourceType
  public let usesRemoteDisplayFallback: Bool
  private let storage: RemoteCoverStorageDirectory
  private let credentialStore: any SourceSessionStore<Driver.Session>
  private let createApi: @Sendable (String) -> Driver.Api
  private let coverCacheResolver: RemoteCoverCacheResolver
  private let driver: Driver

  public init(
    sourceType: SourceType, storage: RemoteCoverStorageDirectory,
    credentialStore: any SourceSessionStore<Driver.Session>,
    createApi: @escaping @Sendable (String) -> Driver.Api,
    coverCacheResolver: RemoteCoverCacheResolver, driver: Driver,
    usesRemoteDisplayFallback: Bool = true
  ) {
    self.sourceType = sourceType
    self.storage = storage
    self.credentialStore = credentialStore
    self.createApi = createApi
    self.coverCacheResolver = coverCacheResolver
    self.driver = driver
    self.usesRemoteDisplayFallback = usesRemoteDisplayFallback
  }

  public func indexedCoverURL(item: ReadableItem, variant: LibraryCoverImageVariant) -> URL? {
    guard item.sourceType == sourceType else { return nil }
    return coverCacheResolver.indexedThumbnail(
      storage: storage, baseFileName: driver.coverCacheFileName(item: item),
      variant: variant.toCoverAssetVariant())
  }

  public func cachedCover(item: ReadableItem, variant: LibraryCoverImageVariant) -> CachedRemoteCover? {
    guard item.sourceType == sourceType else { return nil }
    return coverCacheResolver.cachedCover(
      storage: storage, baseFileName: driver.coverCacheFileName(item: item),
      variant: variant.toCoverAssetVariant(),
      legacyBaseFileNames: driver.legacyCoverCacheFileNames(
        item: item, session: credentialStore.activeSessionFor(item: item))
    ).map {
      CachedRemoteCover(uri: $0.file, isPersistent: $0.isPersistent,
                        matchesRequestedVariant: $0.matchesRequestedVariant)
    }
  }

  public func getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant) async throws -> URL? {
    guard item.sourceType == sourceType else { return nil }
    return try await coverCacheResolver.resolveCoverFile(
      storage: storage, baseFileName: driver.coverCacheFileName(item: item),
      variant: variant.toCoverAssetVariant(),
      legacyBaseFileNames: driver.legacyCoverCacheFileNames(
        item: item, session: credentialStore.activeSessionFor(item: item))
    ) { [self] destination in
      guard let session = credentialStore.activeSessionFor(item: item) else {
        throw MissingCoverSession(source: sourceType)
      }
      try await runWithStoredSessionAddressFailover(
        sessionStore: credentialStore, session: session, createApi: createApi
      ) { api, activeSession in
        let bytes = try await driver.downloadCover(api: api, session: activeSession, item: item)
        try await writeFileAtomically(
          destination: destination, targetDescription: "cached \(sourceType.coverSourceName) cover for \(item.title)"
        ) { try bytes.write(to: $0) }
      }
    }
  }

  public func warmCacheIndexes() async throws {
    try await coverCacheResolver.warmCacheIndexes(storage: storage)
  }

  public func clearCachedCovers() async throws {
    try await coverCacheResolver.clearCachedCovers(storage: storage)
  }
}
