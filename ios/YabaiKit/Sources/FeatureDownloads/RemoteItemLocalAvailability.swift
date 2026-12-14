import CoreModel

public protocol RemoteDocumentReadCache: Sendable {
  func hasCachedDocument(_ item: ReadableItem) -> Bool
}
public final class RemoteItemLocalAvailability: Sendable {
  private let remoteDownloadDataSources: [any RemoteItemDownloadDataSource]
  private let documentReadCaches: [SourceType: any RemoteDocumentReadCache]
  public init(
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    documentReadCaches: [SourceType: any RemoteDocumentReadCache] = [:]
  ) {
    self.remoteDownloadDataSources = remoteDownloadDataSources
    self.documentReadCaches = documentReadCaches
  }
  public func hasStoredDocument(item: ReadableItem) -> Bool {
    remoteDownloadDataSources.downloadDataSourceFor(item: item)?.storedDocumentUri(item: item)
      != nil
      || documentReadCaches[item.sourceType]?.hasCachedDocument(item) == true
  }
  public func canStoreDocument(item: ReadableItem) -> Bool {
    remoteDownloadDataSources.downloadDataSourceFor(item: item) != nil
  }
  public func withoutStoredDocuments(items: [ReadableItem]) -> [ReadableItem] {
    items.filter { !hasStoredDocument(item: $0) }
  }
}
