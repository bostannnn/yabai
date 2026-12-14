import CoreModel
import DataRepository
import FeatureDownloads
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
    supportsReadCache(item) && RemoteDocumentStorage.hasContent(readCacheFileFor(item))
  }

  public func documentUriForReading(_ item: ReadableItem) async throws -> URL? {
    guard supportsReadCache(item) else { return nil }
    let file = readCacheFileFor(item)
    if RemoteDocumentStorage.hasContent(file) { return file }
    guard policy.canAttemptReaderContent(item.sourceType),
      let session = requests.store.activeSessionFor(item: item), let remoteId = item.remoteId
    else { return nil }
    let downloaded = try await RemoteDocumentStorage.withLock(for: file) { [self] in
      if RemoteDocumentStorage.hasContent(file) { return false }
      return try await readCacheMutex.withLock { [self] in
        do {
          try await RemoteDocumentStorage.store(file, description: "reader cache for \(item.title)") {
            [requests] temporary in
            try await requests.download(
              session, item: item, remoteId: remoteId, destination: temporary)
          }
          return true
        } catch {
          if isCancellation(error) { throw CancellationError() }
          try Task.checkCancellation()
          // The address-failover policy treats file I/O as retryable. A local save
          // failure gives us no evidence about this server's reachability.
          if !isCacheWriteFailure(error) {
            policy.recordReaderContentFailure(.GRIMMORY, throwable: error)
          }
          throw error
        }
      }
    }
    if downloaded { policy.recordReaderContentSuccess(.GRIMMORY) }
    return RemoteDocumentStorage.hasContent(file) ? file : nil
  }

  private func supportsReadCache(_ item: ReadableItem) -> Bool {
    item.sourceType == .GRIMMORY && item.format.isBookReaderFormat()
  }

  private func readCacheFileFor(_ item: ReadableItem) -> URL {
    directory.appendingPathComponent(
      item.grimmoryCacheFileName(extension: rootLower(item.format.rawValue)), isDirectory: false)
  }
}

private func isCacheWriteFailure(_ error: any Error) -> Bool {
  if isStorageFull(error) || error is AtomicFileFinalizationError { return true }
  let failure = error as NSError
  if failure.domain == NSCocoaErrorDomain { return (0...1023).contains(failure.code) }
  guard failure.domain == NSPOSIXErrorDomain, let code = Int32(exactly: failure.code) else {
    return false
  }
  switch code {
  case EISDIR, ENOTDIR, EROFS, EFBIG, EDQUOT: return true
  default: return false
  }
}
