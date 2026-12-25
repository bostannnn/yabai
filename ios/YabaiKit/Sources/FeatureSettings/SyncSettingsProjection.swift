import CoreModel
import Foundation

// AppCore owns the queue. These inputs keep its storage types out of Settings.
package enum SyncArtifact: Int, Sendable {
  case progress, entry, session

  var label: String {
    switch self {
    case .progress: "Progress"
    case .entry: "Journal entry"
    case .session: "Reading session"
    }
  }
}

package typealias SyncRow = (
  id: String, title: String, subtitle: String?, source: SourceType, artifact: SyncArtifact,
  failed: Bool, updated: Int64?
)
package typealias SyncGroup = (
  source: SourceType, connectivity: SourceConnectivityState, items: [SyncRow],
  attempted: Int64?, error: String?
)

private func syncStatusLabel(_ group: SyncGroup, failed: Int) -> String {
  if failed > 0 { return "Needs retry" }
  switch group.connectivity {
  case .Offline: return "Offline"
  case .Checking: return "Checking"
  case .Online: return "Online"
  case .Unknown: return "Queued"
  }
}

package func toSyncSettingsUiState(
  groups: [SyncGroup], goneItems: [SyncRow], sourceOrder: [SourceType],
  now: Int64, zone: TimeZone, locale: Locale
) -> SyncSettingsUiState {
  let formatter = DateFormatter()
  formatter.locale = locale
  formatter.timeZone = zone
  formatter.dateStyle = .short
  formatter.timeStyle = .short
  let order = groups.map(\.source).inRailOrder(sourceOrder)
  let sources = order.flatMap { source in groups.filter { $0.source == source } }.map { group in
    let failed = group.items.count(where: \.failed)
    return SyncSettingsSourceGroup(
      sourceLabel: group.source.displayName(), stateLabel: syncStatusLabel(group, failed: failed),
      queuedCount: group.items.count - failed, failedCount: failed,
      lastAttemptLabel: group.attempted.map {
        "Last attempt: " + formatter.string(from: Date(timeIntervalSince1970: Double($0) / 1000))
      }, lastError: group.error,
      items: group.items.map { row in
        SyncSettingsItemRow(
          title: row.title, subtitle: row.subtitle, artifactLabel: row.artifact.label,
          stateLabel: row.failed ? "Failed" : "Queued",
          updatedAtLabel: row.updated.map { "since " + shortDayLabel($0, now, zone) }, itemId: row.id)
      }, sourceType: group.source)
  }
  let items = groups.flatMap(\.items)
  let failed = items.count(where: \.failed)
  let gone = goneItems.sorted { a, b in
    let left = rootLower(a.title)
    let right = rootLower(b.title)
    return textEquals(left, right)
      ? a.artifact.rawValue < b.artifact.rawValue : textLess(left, right)
  }
  return SyncSettingsUiState(
    pendingCount: items.count, queuedCount: items.count - failed, failedCount: failed,
    sourceGroups: sources,
    waitingSinceLabel: items.compactMap(\.updated).min().map { shortDayLabel($0, now, zone) },
    lastAttemptLabel: groups.compactMap(\.attempted).max().map {
      formatSettingsMoment($0, now, zone: zone)
    },
    goneItems: gone.map {
      SyncSettingsGoneItem(
        bookKey: $0.id, title: $0.title, sourceLabel: $0.source.displayName(),
        artifactLabel: $0.artifact.label)
    })
}
