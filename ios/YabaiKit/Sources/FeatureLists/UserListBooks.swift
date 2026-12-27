import CoreModel
import FeatureLibrary
import Foundation
import YabaiUI

public struct UserListBook: Hashable, Sendable, ModelCopying {
  public var entry: UserListEntry
  public var item: ReadableItem?
  public var progress: ItemProgressSummary?
  public init(entry: UserListEntry, item: ReadableItem?, progress: ItemProgressSummary?) {
    self.entry = entry
    self.item = item
    self.progress = progress
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.entry == rhs.entry && lhs.item == rhs.item && lhs.progress == rhs.progress
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.entry)
    hasher.combine(self.item)
    hasher.combine(self.progress)
  }
}

public struct UserListUnderWay: Hashable, Sendable, ModelCopying {
  public var list: UserList
  public var next: UserListBook
  public var position: Int
  public var count: Int
  public var finishedCount: Int
  public init(list: UserList, next: UserListBook, position: Int, count: Int, finishedCount: Int) {
    self.list = list
    self.next = next
    self.position = position
    self.count = count
    self.finishedCount = finishedCount
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.list == rhs.list && lhs.next == rhs.next && lhs.position == rhs.position
      && lhs.count == rhs.count && lhs.finishedCount == rhs.finishedCount
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.list)
    hasher.combine(self.next)
    hasher.combine(self.position)
    hasher.combine(self.count)
    hasher.combine(self.finishedCount)
  }
}

extension UserListBook {
  public var isMissing: Bool { item == nil }
  public var isFinished: Bool { progress?.isFinished == true }
}
public let StalledAfterMillis: Int64 = 21 * 24 * 60 * 60 * 1000
public func sortEntries(_ entries: [UserListEntry], _ order: UserListOrder) -> [UserListEntry] {
  entries.sorted { a, b in
    switch order {
    case .Custom: return a.position < b.position
    case .DateAdded: return a.addedAtEpochMillis > b.addedAtEpochMillis
    case .Title:
      return caseInsensitiveCompare(a.primaryText ?? a.title, b.primaryText ?? b.title) < 0
    case .Published:
      if a.publishedYear != b.publishedYear {
        return (a.publishedYear ?? Int.max) < (b.publishedYear ?? Int.max)
      }
      return caseInsensitiveCompare(a.primaryText ?? a.title, b.primaryText ?? b.title) < 0
    }
  }
}
extension UserList {
  public func sortedEntries() -> [UserListEntry] { sortEntries(entries, order) }
  public func books(
    _ itemsById: ModelStringMap<ReadableItem>,
    _ progressByItemId: ModelStringMap<ItemProgressSummary>
  ) -> [UserListBook] {
    sortedEntries().map { entry in
      let item = itemsById[entry.itemId]
      var progress = progressByItemId[item?.id ?? entry.itemId]
      if kind == .Finished {
        // A series has no progress of its own. A last-screen finish may not be marked.
        progress = (progress ?? ItemProgressSummary(label: "Finished", fraction: 1)).copy { $0.isFinished = true }
      }
      return UserListBook(entry: entry, item: item, progress: progress)
    }
  }
  public func tileCaption(_ progressByItemId: ModelStringMap<ItemProgressSummary>) -> String {
    tileCaption(read: finishedForTile(progressByItemId))
  }
  func finishedForTile(_ progress: ModelStringMap<ItemProgressSummary>) -> Int {
    guard isReadingOrder || kind == .ServerReadingList else { return 0 }
    return entries.count { progress[$0.itemId]?.isFinished == true }
  }
  func tileCaption(read: Int) -> String {
    let count = entries.count
    switch kind {
    case .Finished: return count == 0 ? "Nothing finished yet" : "Updates itself · \(appCount(Int32(clamping: count)))"
    case .Stalled: return count == 0 ? "Nothing stalled" : "Updates itself · \(appCount(Int32(clamping: count)))"
    case .Smart: return count == 0 ? "Updates itself · nothing now" : "Updates itself · \(appCount(Int32(clamping: count)))"
    case .ServerShelf: return "Shelf · \(rootLower(bookCountLabel(count)))"
    case .ServerMagicShelf: return "Magic shelf · \(rootLower(bookCountLabel(count)))"
    case .ServerCollection: return "Collection · \(count) series"
    case .ServerReadingList:
      return read > 0
        ? "Reading list · \(read) of \(count) read"
        : "Reading list · \(count == 1 ? "1 issue" : "\(count) issues")"
    default:
      return isReadingOrder && count > 0 && read > 0
        ? "\(read) of \(count) read" : bookCountLabel(count)
    }
  }
}
extension Array where Element == UserListBook {
  var nextToReadIndex: Index? { firstIndex { !$0.isMissing && !$0.isFinished } }
  public func nextToRead() -> UserListBook? { nextToReadIndex.map { self[$0] } }
  public func summaryLine() -> String {
    let read = filter(\.isFinished).count
    let missing = filter { $0.isMissing && $0.entry.itemId.hasPrefix("cbl:") }.count
    let summary = read == 0 ? bookCountLabel(count) : "\(bookCountLabel(count)) · \(read) read"
    return missing == 0 ? summary : "\(summary) · \(missing) missing"
  }
}
public func stalledList(
  _ items: [ReadableItem], _ progressByItemId: ModelStringMap<ItemProgressSummary>,
  nowEpochMillis: Int64, stalledAfterMillis: Int64 = StalledAfterMillis
) -> UserList {
  let cutoff = nowEpochMillis &- stalledAfterMillis
  let stalled = distinctBy(
    items.filter { item in
      guard !item.isSeriesContainer(), let p = progressByItemId[item.id] else { return false }
      return Optional(p).readingStatus() == .IN_PROGRESS && p.lastReadAtEpochMillis >= 1
        && p.lastReadAtEpochMillis <= cutoff
    }, { textKey($0.id) }
  ).sorted {
    (progressByItemId[$0.id]?.lastReadAtEpochMillis ?? 0)
      > (progressByItemId[$1.id]?.lastReadAtEpochMillis ?? 0)
  }
  return UserList(
    id: UserListIds.Stalled, name: "Stalled",
    description: "Books you started and haven't opened for three weeks.", kind: .Stalled,
    order: .DateAdded, hideFinished: false, createdAtEpochMillis: 0,
    updatedAtEpochMillis: nowEpochMillis, lastOpenedAtEpochMillis: 0,
    entries: stalled.enumerated().map {
      $0.element.toUserListEntry(
        position: $0.offset,
        addedAtEpochMillis: progressByItemId[$0.element.id]?.lastReadAtEpochMillis ?? 0)
    })
}
public func readingOrderUnderWay(
  _ lists: [UserList], _ itemsById: ModelStringMap<ReadableItem>,
  _ progressByItemId: ModelStringMap<ItemProgressSummary>
) -> UserListUnderWay? {
  for list in lists.filter({ $0.isReadingOrder && $0.isEditable && $0.lastOpenedAtEpochMillis > 0 })
    .sorted(by: { $0.lastOpenedAtEpochMillis > $1.lastOpenedAtEpochMillis })
  {
    let books = list.books(itemsById, progressByItemId)
    if let next = books.nextToRead(), let index = books.firstIndex(of: next) {
      return UserListUnderWay(
        list: list, next: next, position: index + 1, count: books.count,
        finishedCount: books.filter(\.isFinished).count)
    }
  }
  return nil
}
public func orderedForScreen(_ stored: [UserList], _ stalled: UserList, _ finished: UserList,
                             recency: ListsRecency = .init()) -> [UserList] {
  stored.filter { $0.kind == .WantToRead } + [stalled]
    + stored.filter { $0.kind == .User || $0.kind == .Smart }.sorted {
      recency.touchedAt($0, nil) > recency.touchedAt($1, nil)
    } + [finished]
}
public func bookCountLabel(_ count: Int) -> String {
  count == 0 ? "No books yet" : count == 1 ? "1 book" : "\(appCount(Int32(clamping: count))) books"
}
public func bookListMemberships(_ itemId: String, _ lists: [UserList])
  -> [LibraryItemListMembership]
{
  func rank(_ list: UserList) -> Int { list.kind == .WantToRead ? 0 : list.server == nil ? 1 : 2 }
  return lists.filter { !$0.kind.worksItselfOut && $0.contains(itemId) }.sorted { rank($0) < rank($1) }
    .map { list in
      let count = list.entries.count
      let source = list.server?.sourceType.displayName() ?? ""
      let size = rootLower(bookCountLabel(list.entries.count))
      let line: String
      if list.isReadingOrder {
        line =
          "Number \((list.sortedEntries().firstIndex { textEquals($0.itemId,itemId) } ?? -1)+1) of \(count) · Read next follows this list"
      } else {
        switch list.kind {
        case .ServerShelf: line = "\(source) shelf · \(size)"
        case .ServerMagicShelf: line = "\(source) magic shelf · \(size)"
        case .Smart: line = "Smart list · \(size)"
        case .User: line = "Your list · \(size)"
        default: line = bookCountLabel(count)
        }
      }
      return LibraryItemListMembership(listId: list.id, name: list.name, line: line)
    }
}
