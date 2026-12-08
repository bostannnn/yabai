import CoreModel
import GRDB

public struct UserListEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "user_lists"
  public var id: String
  public var name: String
  public var description: String?
  public var kind: String
  public var orderMode: String
  public var hideFinished: Bool
  public var createdAtEpochMillis: Int64
  public var updatedAtEpochMillis: Int64
  public var lastOpenedAtEpochMillis: Int64
  public var keepNextDownloaded: Bool
  public var smartFilter: String?

  public init(
    id: String,
    name: String,
    description: String?,
    kind: String,
    orderMode: String,
    hideFinished: Bool,
    createdAtEpochMillis: Int64,
    updatedAtEpochMillis: Int64,
    lastOpenedAtEpochMillis: Int64,
    keepNextDownloaded: Bool = false,
    smartFilter: String? = nil
  ) {
    self.id = id
    self.name = name
    self.description = description
    self.kind = kind
    self.orderMode = orderMode
    self.hideFinished = hideFinished
    self.createdAtEpochMillis = createdAtEpochMillis
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.lastOpenedAtEpochMillis = lastOpenedAtEpochMillis
    self.keepNextDownloaded = keepNextDownloaded
    self.smartFilter = smartFilter
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.name) == textKey(rhs.name)
      && lhs.description.map(textKey) == rhs.description.map(textKey)
      && textKey(lhs.kind) == textKey(rhs.kind)
      && textKey(lhs.orderMode) == textKey(rhs.orderMode)
      && lhs.hideFinished == rhs.hideFinished
      && lhs.createdAtEpochMillis == rhs.createdAtEpochMillis
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
      && lhs.lastOpenedAtEpochMillis == rhs.lastOpenedAtEpochMillis
      && lhs.keepNextDownloaded == rhs.keepNextDownloaded
      && lhs.smartFilter.map(textKey) == rhs.smartFilter.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(name))
    hasher.combine(description.map(textKey))
    hasher.combine(textKey(kind))
    hasher.combine(textKey(orderMode))
    hasher.combine(hideFinished)
    hasher.combine(createdAtEpochMillis)
    hasher.combine(updatedAtEpochMillis)
    hasher.combine(lastOpenedAtEpochMillis)
    hasher.combine(keepNextDownloaded)
    hasher.combine(smartFilter.map(textKey))
  }
}

public struct FinishedListEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "finished_lists"
  public var id: String
  public var listId: String
  public var name: String
  public var startedAtEpochMillis: Int64
  public var finishedAtEpochMillis: Int64
  public var bookCount: Int
  public var seriesCount: Int
  public var readMillis: Int64
  public var itemIds: String

  public init(
    id: String,
    listId: String,
    name: String,
    startedAtEpochMillis: Int64,
    finishedAtEpochMillis: Int64,
    bookCount: Int,
    seriesCount: Int,
    readMillis: Int64,
    itemIds: String
  ) {
    self.id = id
    self.listId = listId
    self.name = name
    self.startedAtEpochMillis = startedAtEpochMillis
    self.finishedAtEpochMillis = finishedAtEpochMillis
    self.bookCount = bookCount
    self.seriesCount = seriesCount
    self.readMillis = readMillis
    self.itemIds = itemIds
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.listId) == textKey(rhs.listId)
      && textKey(lhs.name) == textKey(rhs.name)
      && lhs.startedAtEpochMillis == rhs.startedAtEpochMillis
      && lhs.finishedAtEpochMillis == rhs.finishedAtEpochMillis
      && lhs.bookCount == rhs.bookCount
      && lhs.seriesCount == rhs.seriesCount
      && lhs.readMillis == rhs.readMillis
      && textKey(lhs.itemIds) == textKey(rhs.itemIds)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(listId))
    hasher.combine(textKey(name))
    hasher.combine(startedAtEpochMillis)
    hasher.combine(finishedAtEpochMillis)
    hasher.combine(bookCount)
    hasher.combine(seriesCount)
    hasher.combine(readMillis)
    hasher.combine(textKey(itemIds))
  }
}

public struct UserListEntryEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "user_list_entries"
  public var listId: String
  public var itemId: String
  public var position: Int
  public var addedAtEpochMillis: Int64
  public var sourceType: String
  public var libraryId: String
  public var itemTitle: String
  public var itemPrimaryText: String?
  public var itemSecondaryText: String?
  public var coverUrl: String?
  public var itemKind: String
  public var format: String

  public init(
    listId: String,
    itemId: String,
    position: Int,
    addedAtEpochMillis: Int64,
    sourceType: String,
    libraryId: String,
    itemTitle: String,
    itemPrimaryText: String?,
    itemSecondaryText: String?,
    coverUrl: String?,
    itemKind: String,
    format: String
  ) {
    self.listId = listId
    self.itemId = itemId
    self.position = position
    self.addedAtEpochMillis = addedAtEpochMillis
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.itemPrimaryText = itemPrimaryText
    self.itemSecondaryText = itemSecondaryText
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.listId) == textKey(rhs.listId)
      && textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.position == rhs.position
      && lhs.addedAtEpochMillis == rhs.addedAtEpochMillis
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.itemPrimaryText.map(textKey) == rhs.itemPrimaryText.map(textKey)
      && lhs.itemSecondaryText.map(textKey) == rhs.itemSecondaryText.map(textKey)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && textKey(lhs.itemKind) == textKey(rhs.itemKind)
      && textKey(lhs.format) == textKey(rhs.format)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(listId))
    hasher.combine(textKey(itemId))
    hasher.combine(position)
    hasher.combine(addedAtEpochMillis)
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(textKey(itemTitle))
    hasher.combine(itemPrimaryText.map(textKey))
    hasher.combine(itemSecondaryText.map(textKey))
    hasher.combine(coverUrl.map(textKey))
    hasher.combine(textKey(itemKind))
    hasher.combine(textKey(format))
  }
}
