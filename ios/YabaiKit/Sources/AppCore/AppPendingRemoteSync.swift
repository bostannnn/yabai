import CoreModel
import DataRepository

public enum AppPendingRemoteSyncItemState: String, Hashable, Sendable {
  case QUEUED, FAILED
}

public struct AppRemoteSyncAttempt: Hashable, Sendable {
  public var attemptedAtEpochMillis: Int64
  public var errorMessage: String?
  public var artifact: RemoteSyncArtifact?

  public init(
    attemptedAtEpochMillis: Int64, errorMessage: String? = nil, artifact: RemoteSyncArtifact? = nil
  ) {
    self.attemptedAtEpochMillis = attemptedAtEpochMillis
    self.errorMessage = errorMessage
    self.artifact = artifact
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.attemptedAtEpochMillis == rhs.attemptedAtEpochMillis
      && lhs.errorMessage.map(textKey) == rhs.errorMessage.map(textKey) && lhs.artifact == rhs.artifact
  }
}

public struct AppPendingRemoteSyncItem: Hashable, Sendable {
  // The key and its inputs stay together for the lifetime of the value.
  public let artifact: RemoteSyncArtifact
  public let artifactInstanceId: String
  public let itemId: String
  public let itemTitle: String
  public var itemSubtitle: String?
  public let sourceType: SourceType
  public let state: AppPendingRemoteSyncItemState
  public let updatedAtEpochMillis: Int64?
  public let sortKey: String

  public init(
    artifact: RemoteSyncArtifact, artifactInstanceId: String, itemId: String, itemTitle: String,
    itemSubtitle: String? = nil, sourceType: SourceType, state: AppPendingRemoteSyncItemState,
    updatedAtEpochMillis: Int64?
  ) {
    self.artifact = artifact
    self.artifactInstanceId = artifactInstanceId
    self.itemId = itemId
    self.itemTitle = itemTitle
    self.itemSubtitle = itemSubtitle
    self.sourceType = sourceType
    self.state = state
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.sortKey = [
      sourceType.rawValue, state.rawValue, artifact.rawValue, itemTitle, itemId, artifactInstanceId,
      String(updatedAtEpochMillis ?? 0),
    ].joined(separator: ":")
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.artifact == rhs.artifact && textEquals(lhs.artifactInstanceId, rhs.artifactInstanceId)
      && textEquals(lhs.itemId, rhs.itemId) && textEquals(lhs.itemTitle, rhs.itemTitle)
      && lhs.itemSubtitle.map(textKey) == rhs.itemSubtitle.map(textKey)
      && lhs.sourceType == rhs.sourceType && lhs.state == rhs.state
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
}

public struct AppPendingRemoteSyncSourceGroup: Hashable, Sendable {
  public var sourceType: SourceType
  public var connectivityState: SourceConnectivityState
  public var items: [AppPendingRemoteSyncItem]
  public var lastAttempt: AppRemoteSyncAttempt?

  public init(
    sourceType: SourceType, connectivityState: SourceConnectivityState,
    items: [AppPendingRemoteSyncItem], lastAttempt: AppRemoteSyncAttempt? = nil
  ) {
    self.sourceType = sourceType
    self.connectivityState = connectivityState
    self.items = items
    self.lastAttempt = lastAttempt
  }

  public var queuedCount: Int { items.count { $0.state == .QUEUED } }
  public var failedCount: Int { items.count { $0.state == .FAILED } }
  public var totalCount: Int { items.count }
}

public struct AppPendingRemoteSyncSummary: Hashable, Sendable {
  public var groups: [AppPendingRemoteSyncSourceGroup]
  /// Removed books are outside the groups and never count toward pending uploads.
  public var goneItems: [AppPendingRemoteSyncItem]

  public init(
    groups: [AppPendingRemoteSyncSourceGroup] = [], goneItems: [AppPendingRemoteSyncItem] = []
  ) {
    self.groups = groups
    self.goneItems = goneItems
  }

  public var queuedCount: Int { groups.reduce(0) { $0 + $1.queuedCount } }
  public var failedCount: Int { groups.reduce(0) { $0 + $1.failedCount } }
  public var totalCount: Int { groups.reduce(0) { $0 + $1.totalCount } }
  public var hasPending: Bool { totalCount > 0 }
  public var goneItemIds: ModelStringSet { ModelStringSet(goneItems.lazy.map(\.itemId)) }
}

extension AppPendingRemoteSyncSummary {
  public func withAttempts(_ attemptsBySource: ModelOrderedMap<SourceType, AppRemoteSyncAttempt>) -> Self {
    var result = self
    result.groups = groups.map { group in
      var copy = group
      copy.lastAttempt = attemptsBySource[group.sourceType]
      return copy
    }
    return result
  }
}

extension SyncState {
  public func toPendingRemoteSyncItemState() -> AppPendingRemoteSyncItemState? {
    switch self {
    case .DIRTY: .QUEUED
    case .FAILED: .FAILED
    case .CLEAN, .SYNCING, .LOCAL_ONLY: nil
    }
  }
}
