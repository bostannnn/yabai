import CoreModel
import DataRepository
import Foundation

public final class RemoteDocumentReadCache: Sendable {
  private let directory: URL
  private let requests: GrimmorySessionRequests
  private let policy: RemoteSourceConnectivityPolicy
  private let readCacheMutex = AsyncMutex()

  public init(
    cacheDirectory: URL, grimmoryApiFactory: any GrimmoryApiFactory,
    grimmoryCredentialStore: any GrimmoryCredentialStore,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    directory = cacheDirectory.appendingPathComponent(
      "grimmory-reader-documents", isDirectory: true)
    requests = GrimmorySessionRequests(grimmoryApiFactory, grimmoryCredentialStore)
    policy = remoteSourceConnectivityPolicy
  }

  public func hasCachedDocument(_ item: ReadableItem) -> Bool {
    supportsReadCache(item) && hasReadableContent(readCacheFileFor(item))
  }

  public func documentUriForReading(_ item: ReadableItem) async throws -> URL? {
    guard supportsReadCache(item) else { return nil }
    let file = readCacheFileFor(item)
    if hasReadableContent(file) { return file }
    guard policy.canAttemptReaderContent(item.sourceType),
      let session = requests.store.activeSessionFor(item: item), let remoteId = item.remoteId
    else { return nil }
    let downloaded = try await readCacheMutex.withLock { [self] in
      if hasReadableContent(file) { return false }
      do {
        try await requests.download(
          session, item: item, remoteId: remoteId, destination: file,
          description: "reader cache for \(item.title)")
        return true
      } catch {
        if isCancellation(error) { throw CancellationError() }
        try Task.checkCancellation()
        policy.recordReaderContentFailure(.GRIMMORY, throwable: error)
        throw error
      }
    }
    if downloaded { policy.recordReaderContentSuccess(.GRIMMORY) }
    return hasReadableContent(file) ? file : nil
  }

  private func supportsReadCache(_ item: ReadableItem) -> Bool {
    item.sourceType == .GRIMMORY && item.format.isBookReaderFormat()
  }

  private func readCacheFileFor(_ item: ReadableItem) -> URL {
    directory.appendingPathComponent(
      item.grimmoryCacheFileName(extension: rootLower(item.format.rawValue)), isDirectory: false)
  }

  private func hasReadableContent(_ file: URL) -> Bool {
    guard let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
      attributes[.type] as? FileAttributeType == .typeRegular,
      let size = attributes[.size] as? NSNumber
    else { return false }
    return size.int64Value > 0
  }
}
