import CoreModel
import DataRepository
import FeatureDownloads
import OSLog

extension Array where Element == SourceProgressSyncFailure {
  public func withoutDownloadedReachabilityFailures(
    attemptedItems: [ReadableItem], remoteItemLocalAvailability: RemoteItemLocalAvailability
  ) -> Self {
    guard !isEmpty, !attemptedItems.isEmpty else { return self }
    let items = Dictionary(grouping: attemptedItems, by: \.sourceType)
    return filter { failure in
      guard isRemoteServerAddressRetryableFailure(failure.throwable),
        let books = items[failure.sourceType], !books.isEmpty else { return true }
      return !books.allSatisfy { remoteItemLocalAvailability.hasStoredDocument(item: $0) }
    }
  }

  @MainActor func reportPendingFailures(
    items: [ReadableItem], availability: RemoteItemLocalAvailability, startup: Bool,
    onSyncFailures: PendingSyncFailureReporter
  ) {
    let reportable = withoutDownloadedReachabilityFailures(
      attemptedItems: items, remoteItemLocalAvailability: availability)
    let logger = Logger(
      subsystem: "com.example.unifiedreader", category: startup ? "ProgressSyncStartup" : "ProgressFlush")
    for failure in reportable {
      let prefix = startup ? "Unable to push pending startup remote artifact for "
        : "Unable to push pending remote artifact for "
      let message = prefix + failure.sourceType.rawValue + "."
      logger.warning("\(message, privacy: .public) \(String(describing: failure.throwable))")
    }
    onSyncFailures(reportable)
  }
}

public typealias PendingSyncFailureReporter = @MainActor @Sendable ([SourceProgressSyncFailure]) -> Void
