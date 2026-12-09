import CoreModel
import DataRepository
import Foundation

public final class RemoteDocumentDownloadRepository<Session: StoredSourceSession>:
  RemoteItemDownloadDataSource
{
  public let sourceType: SourceType
  private let filesDirectory: URL
  private let storageDirectoryName: String
  private let supportedFormats: Set<FormatType>
  private let sessionStore: any SourceSessionStore<Session>
  private let missingSessionMessage: String
  private let download: @Sendable (Session, ReadableItem, String, URL) async throws -> Void
  private let onStoredDocumentChanged: @Sendable (ReadableItem) -> Void
  private let cacheFileName: @Sendable (ReadableItem, String) -> String
  private let documentDownloadMutex = AsyncMutex()
  public init(
    sourceType: SourceType, filesDirectory: URL, storageDirectoryName: String,
    supportedFormats: Set<FormatType>, sessionStore: any SourceSessionStore<Session>,
    missingSessionMessage: String,
    download: @escaping @Sendable (Session, ReadableItem, String, URL) async throws -> Void,
    onStoredDocumentChanged: @escaping @Sendable (ReadableItem) -> Void = { _ in },
    cacheFileName: @escaping @Sendable (ReadableItem, String) -> String = {
      $0.remoteDocumentCacheFileName(extension: $1)
    }
  ) {
    self.sourceType = sourceType
    self.filesDirectory = filesDirectory
    self.storageDirectoryName = storageDirectoryName
    self.supportedFormats = supportedFormats
    self.sessionStore = sessionStore
    self.missingSessionMessage = missingSessionMessage
    self.download = download
    self.onStoredDocumentChanged = onStoredDocumentChanged
    self.cacheFileName = cacheFileName
  }
  public func supports(item: ReadableItem) -> Bool {
    item.sourceType == sourceType && supportedFormats.contains(item.format)
  }
  public func storedDocumentUri(item: ReadableItem) -> URL? {
    guard supports(item: item) else { return nil }
    let file = localFileFor(item: item)
    guard let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
      attributes[.type] as? FileAttributeType == .typeRegular,
      let size = attributes[.size] as? NSNumber, size.int64Value > 0
    else { return nil }
    return file
  }
  public func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    try await prepareDocumentForReading(item: item)?.uri
  }
  public func prepareDocumentForReading(item: ReadableItem) async throws
    -> RemoteItemDownloadResult?
  {
    guard supports(item: item) else { return nil }
    if let uri = storedDocumentUri(item: item) {
      return RemoteItemDownloadResult(uri: uri, downloadedFromNetwork: false)
    }
    let file = localFileFor(item: item)
    let downloaded = try await documentDownloadMutex.withLock {
      if self.storedDocumentUri(item: item) != nil { return false }
      guard let session = self.sessionStore.activeSessionFor(item: item) else {
        throw DownloadError(self.missingSessionMessage)
      }
      guard let remoteId = item.remoteId else {
        throw DownloadError("Unable to resolve \(rootLower(self.sourceType.rawValue)) item id.")
      }
      try await self.download(session, item, remoteId, file)
      self.onStoredDocumentChanged(item)
      return true
    }
    return storedDocumentUri(item: item).map {
      RemoteItemDownloadResult(uri: $0, downloadedFromNetwork: downloaded)
    }
  }
  public func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    try Task.checkCancellation()
    return ModelStringSet(items.filter { storedDocumentUri(item: $0) != nil }.map(\.id))
  }
  public func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    try Task.checkCancellation()
    guard supports(item: item) else { return false }
    let file = localFileFor(item: item)
    guard FileManager.default.fileExists(atPath: file.path) else { return false }
    // File.delete returns false on failure and does not recursively remove directories.
    if (try? file.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
      guard let children = try? FileManager.default.contentsOfDirectory(atPath: file.path),
        children.isEmpty
      else { return false }
    }
    do { try FileManager.default.removeItem(at: file) } catch {
      try Task.checkCancellation()
      return false
    }
    onStoredDocumentChanged(item)
    return true
  }
  private func localFileFor(item: ReadableItem) -> URL {
    filesDirectory.appendingPathComponent(storageDirectoryName, isDirectory: true)
      .appendingPathComponent(
        cacheFileName(item, rootLower(item.format.rawValue)), isDirectory: false)
  }
}
extension ReadableItem {
  @usableFromInline internal func remoteDocumentCacheFileName(extension fileExtension: String)
    -> String
  {
    ([id.toSafeFileSegment()] + [remoteFileId?.toSafeFileSegment()].compactMap { $0 }).joined(
      separator: "-") + ".\(fileExtension)"
  }
}
