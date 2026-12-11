import CoreModel
import FeatureLibrary
import Foundation

public struct FinishedList: Hashable, Sendable, ModelCopying {
  public var id: String
  public var listId: String
  public var name: String
  public var startedAtEpochMillis: Int64
  public var finishedAtEpochMillis: Int64
  public var bookCount: Int
  public var seriesCount: Int
  public var readMillis: Int64
  public var itemIds: [String]
  public init(
    id: String, listId: String, name: String, startedAtEpochMillis: Int64,
    finishedAtEpochMillis: Int64, bookCount: Int, seriesCount: Int, readMillis: Int64,
    itemIds: [String]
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
    textKey(lhs.id) == textKey(rhs.id) && textKey(lhs.listId) == textKey(rhs.listId)
      && textKey(lhs.name) == textKey(rhs.name)
      && lhs.startedAtEpochMillis == rhs.startedAtEpochMillis
      && lhs.finishedAtEpochMillis == rhs.finishedAtEpochMillis && lhs.bookCount == rhs.bookCount
      && lhs.seriesCount == rhs.seriesCount && lhs.readMillis == rhs.readMillis
      && lhs.itemIds.map(textKey) == rhs.itemIds.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(textKey(self.listId))
    hasher.combine(textKey(self.name))
    hasher.combine(self.startedAtEpochMillis)
    hasher.combine(self.finishedAtEpochMillis)
    hasher.combine(self.bookCount)
    hasher.combine(self.seriesCount)
    hasher.combine(self.readMillis)
    hasher.combine(self.itemIds.map(textKey))
  }
}

extension UserList {
  public func isReadToTheEnd(
    _ justFinishedItemId: String, _ itemsById: ModelStringMap<ReadableItem>,
    _ progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> Bool {
    contains(justFinishedItemId)
      && books(itemsById, progressByItemId).allSatisfy {
        textEquals($0.entry.itemId, justFinishedItemId) || $0.isFinished || $0.isMissing
      }
  }
  public func toFinishedList(
    _ itemsById: ModelStringMap<ReadableItem>, _ sessions: [JournalReadingSession],
    nowEpochMillis: Int64
  ) -> FinishedList {
    let ids = sortedEntries().map(\.itemId)
    let idSet = ModelStringSet(sortedEntries().map(\.itemId))
    let own = sessions.filter { idSet.contains($0.itemId) }
    let series = ModelStringSet(
      ids.compactMap { id -> String? in
        guard let item = itemsById[id],
          let name = item.comicMetadata?.series ?? item.bookMetadata?.seriesName
        else { return nil }
        let key = rootLower(trimmed(name))
        return key.isEmpty ? nil : key
      })
    return FinishedList(
      id: id, listId: id, name: name,
      startedAtEpochMillis: own.map(\.startedAtEpochMillis).min().map { min($0, nowEpochMillis) }
        ?? (createdAtEpochMillis > 0 ? createdAtEpochMillis : nowEpochMillis),
      finishedAtEpochMillis: nowEpochMillis, bookCount: ids.count, seriesCount: series.count,
      readMillis: own.reduce(0) { $0 &+ $1.durationMillis }, itemIds: ids)
  }
}
extension Array where Element == FinishedList {
  public func alreadyKeeps(_ list: UserList) -> Bool {
    contains { textEquals($0.listId, list.id) && $0.bookCount == list.entries.count }
  }
}
