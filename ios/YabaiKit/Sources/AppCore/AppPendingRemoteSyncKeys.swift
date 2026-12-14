import CoreModel
import DataRepository
import FeatureReaderCore

public struct PendingRemoteSyncKey: Hashable, Sendable {
  public let artifact: RemoteSyncArtifact
  public let itemId: String
  public let syncState: String
  public let updatedAtEpochMillis: Int64?
  public let sortKey: String

  public init(artifact: RemoteSyncArtifact, itemId: String, syncState: String, updatedAtEpochMillis: Int64?) {
    self.artifact = artifact
    self.itemId = itemId
    self.syncState = syncState
    self.updatedAtEpochMillis = updatedAtEpochMillis
    sortKey = "\(artifact.rawValue):\(itemId):\(updatedAtEpochMillis ?? 0):\(syncState)"
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.artifact == rhs.artifact && textEquals(lhs.itemId, rhs.itemId)
      && textEquals(lhs.syncState, rhs.syncState) && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }

  var autoFlushKey: AppRemoteArtifactAutoFlushKey {
    .init(artifact: artifact, itemId: itemId, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}

extension SyncState {
  public func isPendingSync() -> Bool { toPendingRemoteSyncItemState() != nil }
}
extension ReaderProgressSnapshot {
  public func isPendingRemoteSync() -> Bool { syncState.isPendingSync() }
  var pendingKey: PendingRemoteSyncKey {
    .init(artifact: .PROGRESS, itemId: itemId, syncState: syncState.rawValue,
          updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
extension ItemJournalEntry {
  public func pendingRemoteSyncKey() -> PendingRemoteSyncKey? {
    guard syncState.isPendingSync() else { return nil }
    return .init(artifact: .JOURNAL_ENTRY, itemId: itemId, syncState: syncState.rawValue,
                 updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
extension JournalReadingSession {
  public func pendingRemoteSyncKey() -> PendingRemoteSyncKey? {
    guard syncState.isPendingSync() else { return nil }
    return .init(artifact: .READING_SESSION, itemId: itemId, syncState: syncState.rawValue,
                 updatedAtEpochMillis: endedAtEpochMillis)
  }
}

public func pendingProgressKeys(_ progressByItemId: ModelStringMap<ReaderProgressSnapshot>)
  -> [PendingRemoteSyncKey]
{
  progressByItemId.values.filter { $0.isPendingRemoteSync() }
    .sorted { textLess($0.itemId, $1.itemId) }.map(\.pendingKey)
}

public func pendingJournalKeys(_ snapshot: JournalSnapshot) -> [PendingRemoteSyncKey] {
  snapshot.entries.compactMap { $0.pendingRemoteSyncKey() }
    + snapshot.sessions.compactMap { $0.pendingRemoteSyncKey() }
}

public func pendingSyncKeys(
  progressByItemId: ModelStringMap<ReaderProgressSnapshot>, journalSnapshot: JournalSnapshot
) -> [PendingRemoteSyncKey] {
  (pendingProgressKeys(progressByItemId) + pendingJournalKeys(journalSnapshot))
    .sorted { textLess($0.sortKey, $1.sortKey) }
}

extension Array where Element == PendingRemoteSyncKey {
  public func toAutoFlushKeys() -> [AppRemoteArtifactAutoFlushKey] {
    Array<AppRemoteArtifactAutoFlushKey>(ModelOrderedSet(lazy.map(\.autoFlushKey)))
  }
  public func resolvableIn(_ catalogItems: [ReadableItem]) -> ModelStringSet {
    guard !isEmpty, !catalogItems.isEmpty else { return [] }
    let ids = ModelStringSet(lazy.map(\.itemId))
    return ModelStringSet(catalogItems.lazy.map(\.id).filter(ids.contains))
  }
}
