import CoreModel
import FeatureLibrary
import Foundation

public struct CachedRemoteCover: Hashable, Sendable {
  public let uri: URL
  public let isPersistent: Bool
  public let matchesRequestedVariant: Bool

  public init(uri: URL, isPersistent: Bool, matchesRequestedVariant: Bool = true) {
    self.uri = uri
    self.isPersistent = isPersistent
    self.matchesRequestedVariant = matchesRequestedVariant
  }
}

public protocol RemoteCoverDataSource: Sendable {
  var sourceType: SourceType { get }
  var usesRemoteDisplayFallback: Bool { get }
  func cachedCover(item: ReadableItem, variant: LibraryCoverImageVariant) -> CachedRemoteCover?
  func getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant) async throws -> URL?
  func warmCacheIndexes() async throws
  func clearCachedCovers() async throws
}

extension RemoteCoverDataSource {
  public var usesRemoteDisplayFallback: Bool { true }
  public func warmCacheIndexes() async throws {}
}
