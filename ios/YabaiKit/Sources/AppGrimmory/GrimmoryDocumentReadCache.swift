import AppCore
import CoreModel
import Foundation

public final class GrimmoryDocumentReadCache: SourceDocumentReadCache {
  private let cache: RemoteDocumentReadCache
  public init(cache: RemoteDocumentReadCache) { self.cache = cache }
  public func hasCachedDocument(_ item: ReadableItem) -> Bool { cache.hasCachedDocument(item) }
  public func documentUriForReading(_ item: ReadableItem) async throws -> URL? {
    try await cache.documentUriForReading(item)
  }
}
