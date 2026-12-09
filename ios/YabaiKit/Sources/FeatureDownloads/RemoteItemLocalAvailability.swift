import CoreModel

public protocol RemoteDocumentReadCache: Sendable {
  func hasCachedDocument(_ item: ReadableItem) -> Bool
}
public final class RemoteItemLocalAvailability: Sendable {
  private let remoteDownloadDataSources: [any RemoteItemDownloadDataSource]
  private let remoteDocumentReadCache: (any RemoteDocumentReadCache)?
  public init(
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    remoteDocumentReadCache: (any RemoteDocumentReadCache)? = nil
  ) {
    self.remoteDownloadDataSources = remoteDownloadDataSources
    self.remoteDocumentReadCache = remoteDocumentReadCache
  }
  public func hasStoredDocument(item: ReadableItem) -> Bool {
    remoteDownloadDataSources.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item)
      != nil
      || remoteDocumentReadCache?.hasCachedDocument(item) == true
  }
  public func canStoreDocument(item: ReadableItem) -> Bool {
    remoteDownloadDataSources.downloadDataSourceFor(item: item) != nil
  }
  public func withoutStoredDocuments(items: [ReadableItem]) -> [ReadableItem] {
    items.filter { !hasStoredDocument(item: $0) }
  }
}
