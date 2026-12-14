import CoreModel
import Foundation

public protocol RemoteItemDownloadDataSource: Sendable {
  var sourceType: SourceType { get }
  func supports(item: ReadableItem) -> Bool
  func storedDocumentUri(item: ReadableItem) -> URL?
  func getDocumentUri(item: ReadableItem) async throws -> URL?
  func prepareDocumentForReading(item: ReadableItem) async throws -> RemoteItemDownloadResult?
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL?
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool
}

extension RemoteItemDownloadDataSource {
  public func supports(item: ReadableItem) -> Bool { item.sourceType == sourceType }
  public func getDocumentUri(item: ReadableItem) async throws -> URL? {
    if let uri = storedDocumentUri(item: item) { return uri }
    return try await downloadToLocalStorage(item: item)
  }
  public func prepareDocumentForReading(item: ReadableItem) async throws
    -> RemoteItemDownloadResult?
  {
    try await getDocumentUri(item: item).map {
      RemoteItemDownloadResult(uri: $0, downloadedFromNetwork: false)
    }
  }
}
public struct RemoteItemDownloadResult: Hashable, Sendable {
  public let uri: URL
  public let downloadedFromNetwork: Bool
  public init(uri: URL, downloadedFromNetwork: Bool) {
    self.uri = uri
    self.downloadedFromNetwork = downloadedFromNetwork
  }
}

internal struct DownloadError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}
