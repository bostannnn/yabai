import CoreDatabase
import CoreModel

public struct RemoteCatalogSyncGroup: Hashable, Sendable, ModelCopying {
  public var groupId: String
  public var libraryId: String?
  public var fingerprint: String
  public init(groupId: String, libraryId: String?, fingerprint: String) {
    self.groupId = groupId
    self.libraryId = libraryId
    self.fingerprint = fingerprint
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.groupId, rhs.groupId) && lhs.libraryId.map(textKey) == rhs.libraryId.map(textKey)
      && textEquals(lhs.fingerprint, rhs.fingerprint)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(groupId))
    hasher.combine(libraryId.map(textKey))
    hasher.combine(textKey(fingerprint))
  }
}

public struct RemoteCatalogDelta: Hashable, Sendable, ModelCopying {
  public var sourceType: SourceType
  public var libraries: [LibraryEntity]
  public var upsertItems: [ReadableItemEntity]
  public var removeItemIds: ModelStringSet
  public var syncGroups: [RemoteCatalogSyncGroupEntity]
  public var removeSyncGroupIds: ModelStringSet
  public init(
    sourceType: SourceType, libraries: [LibraryEntity], upsertItems: [ReadableItemEntity],
    removeItemIds: ModelStringSet = [], syncGroups: [RemoteCatalogSyncGroupEntity] = [],
    removeSyncGroupIds: ModelStringSet = []
  ) {
    self.sourceType = sourceType
    self.libraries = libraries
    self.upsertItems = upsertItems
    self.removeItemIds = removeItemIds
    self.syncGroups = syncGroups
    self.removeSyncGroupIds = removeSyncGroupIds
  }
}

public struct StoredRemoteCatalog: Hashable, Sendable, ModelCopying {
  public var libraries: [LibraryEntity]
  public var items: [ReadableItemEntity]
  public init(libraries: [LibraryEntity], items: [ReadableItemEntity]) {
    self.libraries = libraries
    self.items = items
  }
}

public protocol RemoteCatalogWriter: Sendable {
  func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem]
  func getStoredSourceCatalog(sourceType: SourceType) async throws -> StoredRemoteCatalog?
  func getCatalogSyncGroups(sourceType: SourceType) async throws -> [RemoteCatalogSyncGroup]
  func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws
  func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws
}

extension RemoteCatalogWriter {
  // These are genuine Kotlin defaults, declared as requirements so overrides dispatch dynamically.
  public func getStoredSourceCatalog(sourceType: SourceType) async throws -> StoredRemoteCatalog? {
    nil
  }
  public func getCatalogSyncGroups(sourceType: SourceType) async throws -> [RemoteCatalogSyncGroup]
  { [] }
  public func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity] = [], _defaults: Void = ()
  ) async throws {
    try await replaceSourceCatalog(
      sourceType: sourceType, libraries: libraries, items: items, syncGroups: syncGroups)
  }
}
