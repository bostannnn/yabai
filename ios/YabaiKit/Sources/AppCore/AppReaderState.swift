import CoreModel

public struct AppReaderCompletionState: Hashable, Sendable {
  public var itemId: String
  public var nextItemId: String?

  public init(itemId: String, nextItemId: String?) {
    self.itemId = itemId
    self.nextItemId = nextItemId
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.itemId, rhs.itemId) && lhs.nextItemId.map(textKey) == rhs.nextItemId.map(textKey)
  }
}

/// Read next follows this order while the open book belongs to the list.
public struct AppReaderListContext: Hashable, Sendable {
  public var listId: String
  public var title: String
  public var itemIds: [String]

  public init(listId: String, title: String, itemIds: [String]) {
    self.listId = listId
    self.title = title
    self.itemIds = itemIds
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textEquals(lhs.listId, rhs.listId) && textEquals(lhs.title, rhs.title)
      && (sharesCatalogStorage(lhs.itemIds, rhs.itemIds) || lhs.itemIds.elementsEqual(rhs.itemIds, by: textEquals))
  }
}
