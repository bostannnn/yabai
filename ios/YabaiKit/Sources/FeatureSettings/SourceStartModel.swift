import CoreModel
import Foundation

internal struct FirstSyncState: Hashable, Sendable {
  internal var title: String
  internal var detail: String?
  internal var running: Bool
  internal var failed: Bool
  internal var warning: Bool
  internal var notStarted: Bool
  internal init(
    title: String,
    detail: String?,
    running: Bool,
    failed: Bool = false,
    warning: Bool = false,
    notStarted: Bool = false
  ) {
    self.title = title
    self.detail = detail
    self.running = running
    self.failed = failed
    self.warning = warning
    self.notStarted = notStarted
  }
  internal static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title)
      && lhs.detail.map(textKey) == rhs.detail.map(textKey)
      && lhs.running == rhs.running
      && lhs.failed == rhs.failed
      && lhs.warning == rhs.warning
      && lhs.notStarted == rhs.notStarted
  }
  internal func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(self.detail.map(textKey))
    hasher.combine(self.running)
    hasher.combine(self.failed)
    hasher.combine(self.warning)
    hasher.combine(self.notStarted)
  }
}

internal func firstSyncState(
  _ connection: RemoteSourceConnectionUiState, lastSyncedAtEpochMillis: Int64?,
  startingSync: Bool = false, nowEpochMillis: Int64 = CoreModel.currentEpochMillis(),
  zone: TimeZone = .current
) -> FirstSyncState {
  if connection.isConnecting && connection.activeAction != .connect {
    return FirstSyncState(
      title: "Getting your library", detail: connection.syncProgressLabel, running: true)
  }
  guard let lastSyncedAtEpochMillis else {
    if connection.isError && nonblank(connection.message) != nil {
      return FirstSyncState(
        title: "The library didn't sync", detail: connection.message, running: false, failed: true)
    }
    if startingSync {
      return FirstSyncState(title: "Getting your library", detail: nil, running: true)
    }
    return FirstSyncState(
      title: "Your first sync", detail: "Sync to bring in your titles.", running: false, notStarted: true)
  }
  if connection.isError && nonblank(connection.message) != nil {
    return FirstSyncState(
      title: "Your library is here", detail: connection.message, running: false, warning: true)
  }
  return FirstSyncState(
    title: "Your library is here",
    detail: "Synced \(formatSettingsMoment(lastSyncedAtEpochMillis, nowEpochMillis, zone: zone))",
    running: false)
}
