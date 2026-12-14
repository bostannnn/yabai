import CoreModel
import FeatureDownloads
import Foundation

// The dispatcher owns its listeners, including downloaded pages' archive records.
// A content repository also retains the dispatcher. Borrow the graph-owned
// repository on this one edge so its listener cannot keep the graph alive.
struct ArchiveDownloadReference: RemoteItemDownloadDataSource {
  let sourceType: SourceType
  private weak var repository: (any RemoteItemDownloadDataSource & AnyObject)?

  init(_ repository: any RemoteItemDownloadDataSource & AnyObject) {
    sourceType = repository.sourceType
    self.repository = repository
  }

  func supports(item: ReadableItem) -> Bool { repository?.supports(item: item) == true }

  func storedDocumentUri(item: ReadableItem) -> URL? { repository?.storedDocumentUri(item: item) }

  private func target() throws -> any RemoteItemDownloadDataSource {
    guard let repository else { throw CancellationError() }
    return repository
  }

  func getDocumentUri(item: ReadableItem) async throws -> URL? {
    try await target().getDocumentUri(item: item)
  }

  func prepareDocumentForReading(item: ReadableItem) async throws -> RemoteItemDownloadResult? {
    try await target().prepareDocumentForReading(item: item)
  }

  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    try await target().downloadToLocalStorage(item: item)
  }

  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    try await target().storedDocumentItemIds(items: items)
  }

  func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    try await target().deleteStoredDocument(item: item)
  }
}
