import CoreModel
import DataLocal
import FeatureDownloads
import Foundation

/// Resolves the file for a reader after access and preparation have been decided.
package struct ReaderDocumentResolver: Sendable {
  private let documents: any LocalDocumentDataSource
  private let downloads: [any RemoteItemDownloadDataSource]
  private let caches: [SourceType: any SourceDocumentReadCache]

  package init(
    localDocumentRepository: any LocalDocumentDataSource,
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    documentReadCaches: [SourceType: any SourceDocumentReadCache]
  ) {
    documents = localDocumentRepository
    downloads = remoteDownloadDataSources
    caches = documentReadCaches
  }

  package func resolve(item: ReadableItem) async throws -> URL? {
    if let local = documents.getDocumentUri(item: item) { return local }
    if let stored = downloads.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item) {
      return stored
    }
    return try await caches[item.sourceType]?.documentUriForReading(item)
  }
}
