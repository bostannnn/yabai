import CoreModel
import DataLocal
import FeatureDownloads
import Foundation

/// Resolves the file for a reader after access and preparation have been decided.
package struct ReaderDocumentResolver: Sendable {
  private let documents: any LocalDocumentDataSource & LocalDocumentHydrator
  private let downloads: [any RemoteItemDownloadDataSource]
  private let caches: [SourceType: any SourceDocumentReadCache]

  package init(
    localDocumentRepository: any LocalDocumentDataSource & LocalDocumentHydrator,
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    documentReadCaches: [SourceType: any SourceDocumentReadCache]
  ) {
    documents = localDocumentRepository
    downloads = remoteDownloadDataSources
    caches = documentReadCaches
  }

  package func resolve(item: ReadableItem) async throws -> URL? {
    // A restored route can reach the reader before the first local catalog snapshot.
    // Share startup's serialized load. An empty lookup is final only after it succeeds.
    if item.sourceType == .LOCAL && !documents.isHydratedFlow.value
      && documents.getDocumentUri(item: item) == nil
    {
      try Task.checkCancellation()
      try await documents.hydrate()
      try Task.checkCancellation()
    }
    if let local = documents.getDocumentUri(item: item) { return local }
    if let stored = downloads.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item) {
      return stored
    }
    return try await caches[item.sourceType]?.documentUriForReading(item)
  }
}
