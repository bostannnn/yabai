import CoreModel
import DataRepository
import FeatureDownloads

public enum ReadableAccessDecision: Hashable, Sendable {
  case LocalFile, DownloadedRemoteFile, PrepareRemoteFile, RemoteStream
  case BlockedRemoteUnavailable(SourceType)
}

public struct ReadableAccessResolver: Sendable {
  private let availability: RemoteItemLocalAvailability
  private let connectivity: RemoteSourceConnectivityPolicy

  public init(
    remoteItemLocalAvailability: RemoteItemLocalAvailability,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    availability = remoteItemLocalAvailability
    connectivity = remoteSourceConnectivityPolicy
  }

  public func resolve(item: ReadableItem) -> ReadableAccessDecision {
    if item.sourceType == .LOCAL { return .LocalFile }
    if availability.hasStoredDocument(item: item) { return .DownloadedRemoteFile }
    guard connectivity.canAttemptReaderContent(item.sourceType) else {
      return .BlockedRemoteUnavailable(item.sourceType)
    }
    if item.sourceType.profile.remoteStreamFormats.contains(item.format) { return .RemoteStream }
    if availability.canStoreDocument(item: item) { return .PrepareRemoteFile }
    // The preparer owns the unsupported-download error too.
    return .PrepareRemoteFile
  }
}
