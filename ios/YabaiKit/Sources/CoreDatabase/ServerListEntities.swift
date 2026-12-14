import CoreModel
import GRDB

public struct ServerListEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "server_lists"
  public var id: String
  public var sourceType: String
  public var kind: String
  public var remoteId: String
  public var name: String
  public var icon: String?
  public var iconType: String?
  public var isPublic: Bool
  public var isOwned: Bool
  public var remoteSortField: String?
  public var remoteItemCount: Int
  public var orderMode: String
  public var hideFinished: Bool
  public var syncedAtEpochMillis: Int64
  public var rules: String?
  public var startYear: Int?
  public var endYear: Int?

  public init(
    id: String,
    sourceType: String,
    kind: String,
    remoteId: String,
    name: String,
    icon: String?,
    iconType: String?,
    isPublic: Bool,
    isOwned: Bool,
    remoteSortField: String?,
    remoteItemCount: Int,
    orderMode: String,
    hideFinished: Bool,
    syncedAtEpochMillis: Int64,
    rules: String? = nil,
    startYear: Int? = nil,
    endYear: Int? = nil
  ) {
    self.id = id
    self.sourceType = sourceType
    self.kind = kind
    self.remoteId = remoteId
    self.name = name
    self.icon = icon
    self.iconType = iconType
    self.isPublic = isPublic
    self.isOwned = isOwned
    self.remoteSortField = remoteSortField
    self.remoteItemCount = remoteItemCount
    self.orderMode = orderMode
    self.hideFinished = hideFinished
    self.syncedAtEpochMillis = syncedAtEpochMillis
    self.rules = rules
    self.startYear = startYear
    self.endYear = endYear
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.kind) == textKey(rhs.kind)
      && textKey(lhs.remoteId) == textKey(rhs.remoteId)
      && textKey(lhs.name) == textKey(rhs.name)
      && lhs.icon.map(textKey) == rhs.icon.map(textKey)
      && lhs.iconType.map(textKey) == rhs.iconType.map(textKey)
      && lhs.isPublic == rhs.isPublic
      && lhs.isOwned == rhs.isOwned
      && lhs.remoteSortField.map(textKey) == rhs.remoteSortField.map(textKey)
      && lhs.remoteItemCount == rhs.remoteItemCount
      && textKey(lhs.orderMode) == textKey(rhs.orderMode)
      && lhs.hideFinished == rhs.hideFinished
      && lhs.syncedAtEpochMillis == rhs.syncedAtEpochMillis
      && lhs.rules.map(textKey) == rhs.rules.map(textKey)
      && lhs.startYear == rhs.startYear
      && lhs.endYear == rhs.endYear
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(kind))
    hasher.combine(textKey(remoteId))
    hasher.combine(textKey(name))
    hasher.combine(icon.map(textKey))
    hasher.combine(iconType.map(textKey))
    hasher.combine(isPublic)
    hasher.combine(isOwned)
    hasher.combine(remoteSortField.map(textKey))
    hasher.combine(remoteItemCount)
    hasher.combine(textKey(orderMode))
    hasher.combine(hideFinished)
    hasher.combine(syncedAtEpochMillis)
    hasher.combine(rules.map(textKey))
    hasher.combine(startYear)
    hasher.combine(endYear)
  }
}

public struct ServerListItemEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "server_list_items"
  public var listId: String
  public var itemId: String
  public var position: Int

  public init(
    listId: String,
    itemId: String,
    position: Int
  ) {
    self.listId = listId
    self.itemId = itemId
    self.position = position
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.listId) == textKey(rhs.listId)
      && textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.position == rhs.position
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(listId))
    hasher.combine(textKey(itemId))
    hasher.combine(position)
  }
}
