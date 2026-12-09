import CoreModel

extension Array where Element == any RemoteItemDownloadDataSource {
  public func downloadDataSourceFor(item: ReadableItem) -> (any RemoteItemDownloadDataSource)? {
    first { $0.supports(item: item) }
  }
}
