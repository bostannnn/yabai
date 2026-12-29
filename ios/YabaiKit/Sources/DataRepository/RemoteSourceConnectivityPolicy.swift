import CoreModel
import Foundation

public final class RemoteSourceConnectivityPolicy: Sendable {
  public let reachabilityFlow = CurrentValueFlow<ModelOrderedMap<SourceType, SourceConnectivityState>>([:])
  public init() {}
  public func reachabilityFor(_ sourceType: SourceType) -> SourceConnectivityState { reachabilityFlow.value[sourceType] ?? .Unknown }
  public func isReachable(_ sourceType: SourceType) -> Bool { reachabilityFor(sourceType) == .Online }
  public func isUnavailable(_ sourceType: SourceType) -> Bool { reachabilityFor(sourceType) == .Offline }
  public func canAttemptReaderContent(_ sourceType: SourceType) -> Bool {
    sourceType != .LOCAL && [.Online, .Unknown].contains(reachabilityFor(sourceType))
  }
  public func canOpenRemoteItem(_ sourceType: SourceType) -> Bool { canAttemptReaderContent(sourceType) }
  public func canAttemptRemoteOpen(_ sourceType: SourceType) -> Bool { canAttemptReaderContent(sourceType) }
  public func canFetchCover(_ sourceType: SourceType) -> Bool { isReachable(sourceType) }
  public func canScheduleDownload(_ sourceType: SourceType) -> Bool { isReachable(sourceType) }
  public func canRunExplicitProbe(_ sourceType: SourceType) -> Bool { sourceType != .LOCAL }
  public func canAttemptDownloadedProgressSync(_ sourceType: SourceType) -> Bool { canAttemptProgressSync(sourceType) }
  public func canFlushDownloadedStartupProgress(_ sourceType: SourceType) -> Bool { canAttemptProgressSync(sourceType) }
  public func canAttemptProgressSync(_ sourceType: SourceType) -> Bool { sourceType != .LOCAL && isReachable(sourceType) }
  public func canFlushStartupProgress(_ sourceType: SourceType, hasStoredDocument: Bool) -> Bool {
    hasStoredDocument ? canFlushDownloadedStartupProgress(sourceType) : canAttemptProgressSync(sourceType)
  }
  public func markReachable(_ sourceType: SourceType) { reachabilityFlow.update { $0[sourceType] = .Online } }
  public func markUnavailable(_ sourceType: SourceType) { reachabilityFlow.update { $0[sourceType] = .Offline } }
  public func markChecking(_ sourceType: SourceType) { reachabilityFlow.update { $0[sourceType] = .Checking } }
  /// Ends a check with its answer, unless a sync or an opened book settled the source while the check was waiting.
  /// An answer from the server still ends Offline: the server has just been reached.
  @discardableResult public func finishChecking(_ sourceType: SourceType, _ state: SourceConnectivityState?) -> Bool {
    var finished = false
    reachabilityFlow.update {
      guard $0[sourceType] == .Checking || ($0[sourceType] == .Offline && state == .Online) else { return }
      $0[sourceType] = state
      finished = true
    }
    return finished
  }
  /// Undoes a check that was cancelled, unless a sync or an opened book settled the source in the meantime.
  @discardableResult public func cancelChecking(_ sourceType: SourceType, _ previous: SourceConnectivityState?) -> Bool {
    var undone = false
    reachabilityFlow.update {
      guard $0[sourceType] == .Checking else { return }
      $0[sourceType] = previous
      undone = true
    }
    return undone
  }
  public func clear(_ sourceType: SourceType) { reachabilityFlow.update { $0[sourceType] = nil } }
  public func markFromFailure(_ sourceType: SourceType, throwable: any Error) {
    if isRemoteServerAddressRetryableFailure(throwable) { markUnavailable(sourceType) }
    else { markReachable(sourceType) }
  }
  public func recordReaderContentSuccess(_ sourceType: SourceType) { markReachable(sourceType) }
  public func recordReaderContentFailure(_ sourceType: SourceType, throwable: any Error) { markFromFailure(sourceType, throwable: throwable) }
  public func recordProgressSyncSuccess(_ sourceType: SourceType) { markReachable(sourceType) }
  public func recordProgressSyncFailure(_ sourceType: SourceType, throwable: any Error) { markFromFailure(sourceType, throwable: throwable) }
  public func markFromSyncFailures(attemptedSourceTypes: ModelOrderedSet<SourceType>, failures: [SourceProgressSyncFailure]) {
    let failed = Set(failures.filter { isRemoteServerAddressRetryableFailure($0.throwable) }.map(\.sourceType))
    for source in attemptedSourceTypes {
      if failed.contains(source) { markUnavailable(source) } else { markReachable(source) }
    }
  }
}
public struct RemoteSourceUnavailableException: Error, LocalizedError, Sendable {
  public let message: String
  public init(sourceType: SourceType) {
    message = "\(sourceType.displayName()) local network cannot be accessed. Only downloaded or cached items can be opened."
  }
  public var errorDescription: String? { message }
}
