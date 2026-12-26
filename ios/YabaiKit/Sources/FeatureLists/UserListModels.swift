import CoreModel
import FeatureLibrary
import Foundation

public struct UserListEntry: Hashable, Sendable, ModelCopying {
  public var itemId: String
  public var position: Int
  public var addedAtEpochMillis: Int64
  public var sourceType: SourceType
  public var libraryId: String
  public var title: String
  public var primaryText: String?
  public var secondaryText: String?
  public var coverUrl: String?
  public var kind: ReadableItemKind
  public var format: FormatType
  public var publishedYear: Int?
  public init(
    itemId: String, position: Int, addedAtEpochMillis: Int64, sourceType: SourceType,
    libraryId: String, title: String, primaryText: String?, secondaryText: String?,
    coverUrl: String?, kind: ReadableItemKind, format: FormatType, publishedYear: Int? = nil
  ) {
    self.itemId = itemId
    self.position = position
    self.addedAtEpochMillis = addedAtEpochMillis
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.title = title
    self.primaryText = primaryText
    self.secondaryText = secondaryText
    self.coverUrl = coverUrl
    self.kind = kind
    self.format = format
    self.publishedYear = publishedYear
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId) && lhs.position == rhs.position
      && lhs.addedAtEpochMillis == rhs.addedAtEpochMillis && lhs.sourceType == rhs.sourceType
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.primaryText.map(textKey) == rhs.primaryText.map(textKey)
      && lhs.secondaryText.map(textKey) == rhs.secondaryText.map(textKey)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey) && lhs.kind == rhs.kind
      && lhs.format == rhs.format && lhs.publishedYear == rhs.publishedYear
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.itemId))
    hasher.combine(self.position)
    hasher.combine(self.addedAtEpochMillis)
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.title))
    hasher.combine(self.primaryText.map(textKey))
    hasher.combine(self.secondaryText.map(textKey))
    hasher.combine(self.coverUrl.map(textKey))
    hasher.combine(self.kind)
    hasher.combine(self.format)
    hasher.combine(self.publishedYear)
  }
}

public struct UserList: Hashable, Sendable, ModelCopying {
  public var id: String
  public var name: String
  public var description: String?
  public var kind: UserListKind
  public var order: UserListOrder
  public var hideFinished: Bool
  public var createdAtEpochMillis: Int64
  public var updatedAtEpochMillis: Int64
  public var lastOpenedAtEpochMillis: Int64
  public var entries: [UserListEntry]
  public var server: ServerListRef?
  public var keepNextDownloaded: Bool
  public var smart: SmartListSpec?
  public var startYear: Int?
  public var endYear: Int?
  public init(
    id: String, name: String, description: String?, kind: UserListKind, order: UserListOrder,
    hideFinished: Bool, createdAtEpochMillis: Int64, updatedAtEpochMillis: Int64,
    lastOpenedAtEpochMillis: Int64, entries: [UserListEntry], server: ServerListRef? = nil,
    keepNextDownloaded: Bool = false, smart: SmartListSpec? = nil, startYear: Int? = nil,
    endYear: Int? = nil
  ) {
    self.id = id
    self.name = name
    self.description = description
    self.kind = kind
    self.order = order
    self.hideFinished = hideFinished
    self.createdAtEpochMillis = createdAtEpochMillis
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.lastOpenedAtEpochMillis = lastOpenedAtEpochMillis
    self.entries = entries
    self.server = server
    self.keepNextDownloaded = keepNextDownloaded
    self.smart = smart
    self.startYear = startYear
    self.endYear = endYear
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    sameListFields(lhs, rhs) && lhs.entries == rhs.entries
  }
  static func sameListFields(_ lhs: Self, _ rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id) && textKey(lhs.name) == textKey(rhs.name)
      && lhs.description.map(textKey) == rhs.description.map(textKey) && lhs.kind == rhs.kind
      && lhs.order == rhs.order && lhs.hideFinished == rhs.hideFinished
      && lhs.createdAtEpochMillis == rhs.createdAtEpochMillis
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
      && lhs.lastOpenedAtEpochMillis == rhs.lastOpenedAtEpochMillis
      && lhs.server == rhs.server && lhs.keepNextDownloaded == rhs.keepNextDownloaded
      && lhs.smart == rhs.smart && lhs.startYear == rhs.startYear && lhs.endYear == rhs.endYear
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(textKey(self.name))
    hasher.combine(self.description.map(textKey))
    hasher.combine(self.kind)
    hasher.combine(self.order)
    hasher.combine(self.hideFinished)
    hasher.combine(self.createdAtEpochMillis)
    hasher.combine(self.updatedAtEpochMillis)
    hasher.combine(self.lastOpenedAtEpochMillis)
    hasher.combine(self.entries)
    hasher.combine(self.server)
    hasher.combine(self.keepNextDownloaded)
    hasher.combine(self.smart)
    hasher.combine(self.startYear)
    hasher.combine(self.endYear)
  }
}

public struct ServerListRef: Hashable, Sendable, ModelCopying {
  public var sourceType: SourceType
  public var remoteId: String
  public var isOwned: Bool
  public init(sourceType: SourceType, remoteId: String, isOwned: Bool) {
    self.sourceType = sourceType
    self.remoteId = remoteId
    self.isOwned = isOwned
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.sourceType == rhs.sourceType && textKey(lhs.remoteId) == textKey(rhs.remoteId)
      && lhs.isOwned == rhs.isOwned
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.remoteId))
    hasher.combine(self.isOwned)
  }
}

public struct UserListDraft: Hashable, Sendable, ModelCopying {
  public var listId: String
  public var name: String
  public var description: String
  public var order: UserListOrder
  public var itemIds: [String]
  public var removedItemIds: ModelStringSet
  public var kind: UserListKind
  public init(
    listId: String, name: String, description: String, order: UserListOrder, itemIds: [String],
    removedItemIds: ModelStringSet = [], kind: UserListKind = .User
  ) {
    self.listId = listId
    self.name = name
    self.description = description
    self.order = order
    self.itemIds = itemIds
    self.removedItemIds = removedItemIds
    self.kind = kind
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.listId) == textKey(rhs.listId) && textKey(lhs.name) == textKey(rhs.name)
      && textKey(lhs.description) == textKey(rhs.description) && lhs.order == rhs.order
      && lhs.itemIds.map(textKey) == rhs.itemIds.map(textKey)
      && lhs.removedItemIds == rhs.removedItemIds && lhs.kind == rhs.kind
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.listId))
    hasher.combine(textKey(self.name))
    hasher.combine(textKey(self.description))
    hasher.combine(self.order)
    hasher.combine(self.itemIds.map(textKey))
    hasher.combine(self.removedItemIds)
    hasher.combine(self.kind)
  }
}

public enum UserListKind: String, CaseIterable, Hashable, Sendable {
  public var worksItselfOut: Bool { self == .Stalled || self == .Finished }
  case User, WantToRead, Stalled, Finished, ServerShelf, ServerReadingList, Smart, ServerMagicShelf,
    ServerCollection
}
public enum UserListOrder: String, CaseIterable, Hashable, Sendable {
  case Custom, DateAdded, Title, Published
  public var label: String {
    switch self {
    case .Custom: "Your order"
    case .DateAdded: "Date added"
    case .Title: "Title"
    case .Published: "Published"
    }
  }
}
public enum UserListIds {
  public static let WantToRead = "list:want-to-read"
  public static let Finished = "list:finished"
  public static let Stalled = "list:stalled"
  public static func newId() -> String { "list:\(rootLower(UUID().uuidString))" }
}
extension UserList {
  public var isReadingOrder: Bool { order == .Custom }
  public var isEditable: Bool { !kind.worksItselfOut && server?.isOwned != false }
  public var orders: [UserListOrder] {
    switch kind {
    case .ServerShelf, .ServerCollection: [.DateAdded, .Title]
    case .Smart, .ServerMagicShelf, .Stalled, .Finished: [.DateAdded, .Title, .Published]
    case .ServerReadingList: [.Custom]
    default: [.Custom, .DateAdded, .Title]
    }
  }
  public var isBuiltFromRules: Bool { kind == .Smart || kind == .ServerMagicShelf || kind.worksItselfOut }
  public func contains(_ itemId: String) -> Bool {
    entries.contains { textEquals($0.itemId, itemId) }
  }
  public func toDraft() -> UserListDraft {
    UserListDraft(
      listId: id, name: name, description: description ?? "", order: order,
      itemIds: (kind == .ServerShelf || kind == .ServerCollection
        ? sortedEntries() : entries.sorted { $0.position < $1.position }).map(\.itemId), kind: kind)
  }
}
extension UserListDraft {
  public var isServerShelf: Bool { kind == .ServerShelf || kind == .ServerCollection }
  public var isOnServer: Bool { isServerShelf || kind == .ServerReadingList }
}
extension ReadableItem {
  public func toUserListEntry(position: Int, addedAtEpochMillis: Int64) -> UserListEntry {
    UserListEntry(
      itemId: id, position: position, addedAtEpochMillis: addedAtEpochMillis,
      sourceType: sourceType, libraryId: libraryId,
      title: title, primaryText: libraryPrimaryText(), secondaryText: librarySecondaryText(),
      coverUrl: coverUrl, kind: kind, format: format, publishedYear: publishedYear)
  }
}
extension UserListEntry {
  public func asReadableItem() -> ReadableItem {
    ReadableItem(
      id: itemId, sourceType: sourceType, libraryId: libraryId, title: title, format: format,
      kind: kind, coverUrl: coverUrl)
  }
}
