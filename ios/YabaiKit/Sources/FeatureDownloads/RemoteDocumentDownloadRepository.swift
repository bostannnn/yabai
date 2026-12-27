import CoreModel
import Darwin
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
    return RemoteDocumentStorage.hasContent(file) ? file : nil
  }
  public func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    try await prepareDocumentForReading(item: item)?.uri
  }
  public func prepareDocumentForReading(item: ReadableItem) async throws
    -> RemoteItemDownloadResult?
  {
    try Task.checkCancellation()
    guard supports(item: item) else { return nil }
    let file = localFileFor(item: item)
    if RemoteDocumentStorage.hasContent(file) {
      return RemoteItemDownloadResult(uri: file, downloadedFromNetwork: false)
    }
    return try await RemoteDocumentStorage.withLock(for: file) { [self] in
      if RemoteDocumentStorage.hasContent(file) {
        return RemoteItemDownloadResult(uri: file, downloadedFromNetwork: false)
      }
      return try await documentDownloadMutex.withLock { [self] in
        guard let session = sessionStore.activeSessionFor(item: item) else {
          throw DownloadError(missingSessionMessage)
        }
        guard let remoteId = item.remoteId else {
          throw DownloadError("Unable to resolve \(rootLower(sourceType.rawValue)) item id.")
        }
        let description = "downloaded \(sourceType.displayName()) file for \(item.title)"
        try await RemoteDocumentStorage.store(file, description: description) { [download] temporary in
          try await download(session, item, remoteId, temporary)
        }
        onStoredDocumentChanged(item)
        return RemoteItemDownloadResult(uri: file, downloadedFromNetwork: true)
      }
    }
  }
  public func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    try Task.checkCancellation()
    // Asked for the whole library after each of its changes: read the folder once, then look only at the books in it.
    let stored = Set(storedFileNames(directory))
    guard !stored.isEmpty else { return ModelStringSet() }
    return ModelStringSet(items.lazy.filter { [self] item in
      supports(item: item) && stored.contains(fileName(item: item)) && storedDocumentUri(item: item) != nil
    }.map(\.id))
  }
  public func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    try Task.checkCancellation()
    guard supports(item: item) else { return false }
    let file = localFileFor(item: item)
    return try await RemoteDocumentStorage.withLock(for: file) { [self] in
      try Task.checkCancellation()
      // Never recursively delete a directory that happens to occupy the file path.
      guard unlink(file.path) == 0 else { return false }
      onStoredDocumentChanged(item)
      return true
    }
  }
  private var directory: URL { filesDirectory.appendingPathComponent(storageDirectoryName, isDirectory: true) }
  private func fileName(item: ReadableItem) -> String { cacheFileName(item, rootLower(item.format.rawValue)) }
  private func localFileFor(item: ReadableItem) -> URL {
    directory.appendingPathComponent(fileName(item: item), isDirectory: false)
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
