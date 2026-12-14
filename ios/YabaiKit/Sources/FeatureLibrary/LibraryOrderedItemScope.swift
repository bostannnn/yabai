import CoreModel
import Foundation

public struct LibraryOrderedItemScope: Hashable, Sendable, ModelCopying {
  public var key: String
  public var itemIds: [String]
  public init(key: String, itemIds: [String]) {
    self.key = key
    self.itemIds = itemIds
  }
}
public final class LibraryOrderedItemContinuationResolver: Sendable {
  public init() {}
  public func nextUnreadAfter(
    currentItem: ReadableItem, orderedItems: [ReadableItem],
    progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> ReadableItem? {
    guard let index = orderedItems.firstIndex(where: { textEquals($0.id, currentItem.id) }) else {
      return nil
    }
    return orderedItems.dropFirst(index + 1).first { progressByItemId[$0.id]?.isComplete != true }
  }
}

extension LibraryOrderedItemScope {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.key) == textKey(rhs.key)
      && lhs.itemIds.map(textKey) == rhs.itemIds.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.key))
    hasher.combine(self.itemIds.map(textKey))
  }
}
