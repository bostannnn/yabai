import CoreModel
import FeatureSettings

public let LIBRARY_AUTO_REFRESH_AFTER_MILLIS: Int64 = 15 * 60 * 1000

@MainActor public final class AppLibraryAutoRefreshCoordinator {
  private let lastSyncedAt: (SourceType) -> Int64?
  private let nowEpochMillis: () -> Int64
  private var lastTriedAt = ModelOrderedMap<SourceType, Int64>()
  public init(lastSyncedAt: @escaping (SourceType) -> Int64?, nowEpochMillis: @escaping () -> Int64)
  {
    self.lastSyncedAt = lastSyncedAt
    self.nowEpochMillis = nowEpochMillis
  }
  public convenience init(sourceSyncTimes: SourceSyncTimeStore) {
    self.init(lastSyncedAt: sourceSyncTimes.lastSyncedAt, nowEpochMillis: currentEpochMillis)
  }
  public func refreshIfDue(state: AppUiState, refresh: () -> Void) {
    let source = state.selectedSource
    guard source.profile.capabilities.contains(.FAST_SYNC),
      let server = state.remoteConnection(source),
      server.hasStoredSession, !server.isConnecting, state.selectedSourceConnectivity != .Offline
    else { return }
    let now = nowEpochMillis()
    if let last = [lastSyncedAt(source), lastTriedAt[source]].compactMap({ $0 }).max(),
      now &- last < LIBRARY_AUTO_REFRESH_AFTER_MILLIS
    {
      return
    }
    lastTriedAt[source] = now
    refresh()
  }
}
