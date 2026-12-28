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
  private let queueMutex = AsyncMutex()
  private let download: @Sendable (Session, ReadableItem, String, URL) async throws -> Void
  private let onStoredDocumentChanged: @Sendable (ReadableItem) -> Void
  private let cacheFileName: @Sendable (ReadableItem, String) -> (stable: String, legacy: [String])
  public convenience init(
    sourceType: SourceType, filesDirectory: URL, storageDirectoryName: String,
    supportedFormats: Set<FormatType>, sessionStore: any SourceSessionStore<Session>,
    missingSessionMessage: String,
    download: @escaping @Sendable (Session, ReadableItem, String, URL) async throws -> Void,
    onStoredDocumentChanged: @escaping @Sendable (ReadableItem) -> Void = { _ in },
    cacheFileName: @escaping @Sendable (ReadableItem, String) -> String = {
      $0.remoteDocumentCacheFileName(extension: $1)
    }
  ) {
    self.init(
      sourceType: sourceType, filesDirectory: filesDirectory, storageDirectoryName: storageDirectoryName,
      supportedFormats: supportedFormats, sessionStore: sessionStore, missingSessionMessage: missingSessionMessage,
      download: download, onStoredDocumentChanged: onStoredDocumentChanged,
      cacheFileName: { (cacheFileName($0, $1), []) })
  }
  package init(
    sourceType: SourceType, filesDirectory: URL, storageDirectoryName: String,
    supportedFormats: Set<FormatType>, sessionStore: any SourceSessionStore<Session>,
    missingSessionMessage: String,
    download: @escaping @Sendable (Session, ReadableItem, String, URL) async throws -> Void,
    onStoredDocumentChanged: @escaping @Sendable (ReadableItem) -> Void,
    cacheFileName: @escaping @Sendable (ReadableItem, String) -> (stable: String, legacy: [String])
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
    return localFileFor(item: item).stored
  }
  public func downloadToLocalStorage(item: ReadableItem) async throws -> URL? {
    // Queue workers wait here before taking a file lock. Readers take only the file lock.
    try await queueMutex.withLock { [self] in
      try await prepareDocumentForReading(item: item)?.uri
    }
  }
  public func prepareDocumentForReading(item: ReadableItem) async throws
    -> RemoteItemDownloadResult?
  {
    try Task.checkCancellation()
    guard supports(item: item) else { return nil }
    let files = localFileFor(item: item)
    if let stored = files.stored {
      return RemoteItemDownloadResult(uri: stored, downloadedFromNetwork: false)
    }
    // Older copies can disappear while a caller waits. Always lock and publish at the stable path.
    let file = files.stable
    return try await RemoteDocumentStorage.withLock(for: file) { [self] in
      if let stored = files.stored {
        return RemoteItemDownloadResult(uri: stored, downloadedFromNetwork: false)
      }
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
      for old in files.legacy { unlink(old.path) }
      onStoredDocumentChanged(item)
      return RemoteItemDownloadResult(uri: file, downloadedFromNetwork: true)
    }
  }
  public func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet {
    try Task.checkCancellation()
    // Asked for the whole library after each of its changes: read the folder once, then look only at the books in it.
    let stored = Set(storedFileNames(directory))
    guard !stored.isEmpty else { return ModelStringSet() }
    return ModelStringSet(items.lazy.filter { [self] item in
      guard supports(item: item) else { return false }
      let names = fileName(item: item)
      guard stored.contains(names.stable) || names.legacy.contains(where: stored.contains) else { return false }
      return storedDocumentUri(item: item) != nil
    }.map(\.id))
  }
  public func deleteStoredDocument(item: ReadableItem) async throws -> Bool {
    try Task.checkCancellation()
    guard supports(item: item) else { return false }
    let files = localFileFor(item: item)
    return try await RemoteDocumentStorage.withLock(for: files.stable) { [self] in
      try Task.checkCancellation()
      // Never recursively delete a directory that happens to occupy the file path.
      var removed = false
      var failed = false
      for file in files.legacy + [files.stable] {
        if unlink(file.path) == 0 { removed = true }
        else if errno != ENOENT { failed = true }
      }
      if removed { onStoredDocumentChanged(item) }
      return removed && !failed
    }
  }
  private var directory: URL { filesDirectory.appendingPathComponent(storageDirectoryName, isDirectory: true) }
  private func fileName(item: ReadableItem) -> (stable: String, legacy: [String]) {
    cacheFileName(item, rootLower(item.format.rawValue))
  }
  private struct DocumentFiles {
    let stable: URL
    let legacy: [URL]
    var stored: URL? {
      RemoteDocumentStorage.hasContent(stable) ? stable : legacy.first(where: RemoteDocumentStorage.hasContent)
    }
  }
  private func localFileFor(item: ReadableItem) -> DocumentFiles {
    let names = fileName(item: item)
    return DocumentFiles(
      stable: directory.appendingPathComponent(names.stable, isDirectory: false),
      legacy: names.legacy.map { directory.appendingPathComponent($0, isDirectory: false) })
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
