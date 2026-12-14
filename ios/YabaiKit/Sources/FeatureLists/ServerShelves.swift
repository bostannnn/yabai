import CoreDatabase
import CoreModel
import DataRepository
import FeatureLibrary
import Foundation
import Synchronization

public struct RemoteShelf: Hashable, Sendable, ModelCopying {
  public var remoteId: String
  public var name: String
  public var icon: String?
  public var iconType: String?
  public var isPublic: Bool
  public var isOwned: Bool
  public var sortField: String?
  public var itemCount: Int
  public var rules: String?
  public var startYear: Int?
  public var endYear: Int?
  public init(
    remoteId: String, name: String, icon: String? = nil, iconType: String? = nil,
    isPublic: Bool = false, isOwned: Bool = true, sortField: String? = nil, itemCount: Int = 0,
    rules: String? = nil, startYear: Int? = nil, endYear: Int? = nil
  ) {
    self.remoteId = remoteId
    self.name = name
    self.icon = icon
    self.iconType = iconType
    self.isPublic = isPublic
    self.isOwned = isOwned
    self.sortField = sortField
    self.itemCount = itemCount
    self.rules = rules
    self.startYear = startYear
    self.endYear = endYear
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.remoteId) == textKey(rhs.remoteId) && textKey(lhs.name) == textKey(rhs.name)
      && lhs.icon.map(textKey) == rhs.icon.map(textKey)
      && lhs.iconType.map(textKey) == rhs.iconType.map(textKey) && lhs.isPublic == rhs.isPublic
      && lhs.isOwned == rhs.isOwned && lhs.sortField.map(textKey) == rhs.sortField.map(textKey)
      && lhs.itemCount == rhs.itemCount && lhs.rules.map(textKey) == rhs.rules.map(textKey)
      && lhs.startYear == rhs.startYear && lhs.endYear == rhs.endYear
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.remoteId))
    hasher.combine(textKey(self.name))
    hasher.combine(self.icon.map(textKey))
    hasher.combine(self.iconType.map(textKey))
    hasher.combine(self.isPublic)
    hasher.combine(self.isOwned)
    hasher.combine(self.sortField.map(textKey))
    hasher.combine(self.itemCount)
    hasher.combine(self.rules.map(textKey))
    hasher.combine(self.startYear)
    hasher.combine(self.endYear)
  }
}

public struct RemoteShelfContents: Hashable, Sendable, ModelCopying {
  public var shelf: RemoteShelf
  public var itemIds: [String]?
  public init(shelf: RemoteShelf, itemIds: [String]?) {
    self.shelf = shelf
    self.itemIds = itemIds
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.shelf == rhs.shelf
      && lhs.itemIds.map { $0.map(textKey) } == rhs.itemIds.map { $0.map(textKey) }
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.shelf)
    hasher.combine(self.itemIds.map { $0.map(textKey) })
  }
}

public struct ServerShelf: Hashable, Sendable, ModelCopying {
  public var id: String
  public var sourceType: SourceType
  public var remote: RemoteShelf
  public var order: UserListOrder
  public var hideFinished: Bool
  public var itemIds: [String]
  public var isOrdered: Bool
  public var kind: UserListKind
  public init(
    id: String, sourceType: SourceType, remote: RemoteShelf, order: UserListOrder,
    hideFinished: Bool, itemIds: [String], isOrdered: Bool = false, kind: UserListKind? = nil
  ) {
    self.id = id
    self.sourceType = sourceType
    self.remote = remote
    self.order = order
    self.hideFinished = hideFinished
    self.itemIds = itemIds
    self.isOrdered = isOrdered
    self.kind = kind ?? (isOrdered ? .ServerReadingList : .ServerShelf)
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id) && lhs.sourceType == rhs.sourceType
      && lhs.remote == rhs.remote && lhs.order == rhs.order && lhs.hideFinished == rhs.hideFinished
      && lhs.itemIds.map(textKey) == rhs.itemIds.map(textKey) && lhs.isOrdered == rhs.isOrdered
      && lhs.kind == rhs.kind
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(self.sourceType)
    hasher.combine(self.remote)
    hasher.combine(self.order)
    hasher.combine(self.hideFinished)
    hasher.combine(self.itemIds.map(textKey))
    hasher.combine(self.isOrdered)
    hasher.combine(self.kind)
  }
}

public protocol ServerShelfClient: Sendable {
  var sourceType: SourceType { get }
  var isOrdered: Bool { get }
  var kind: UserListKind { get }
  func fetchShelves() async throws -> [RemoteShelfContents]?
  func createShelf(name: String) async throws -> RemoteShelf
  func renameShelf(shelf: RemoteShelf, name: String) async throws -> RemoteShelf
  func deleteShelf(remoteId: String) async throws
  func setOnShelf(remoteId: String, itemIds: [String], onShelf: Bool) async throws
  func fetchItems(remoteId: String) async throws -> [String]
  func move(remoteId: String, itemId: String, fromPosition: Int, toPosition: Int) async throws
  func createRuled(name: String, rules: ListRules) async throws -> RemoteShelf
  func updateRuled(shelf: RemoteShelf, name: String, rules: ListRules) async throws -> RemoteShelf
}
extension ServerShelfClient {
  public var isOrdered: Bool { false }
  public var kind: UserListKind { isOrdered ? .ServerReadingList : .ServerShelf }
  public func move(remoteId: String, itemId: String, fromPosition: Int, toPosition: Int)
    async throws
  { throw ListsError.illegalState("This server keeps no order for its lists.") }
  public func createRuled(name: String, rules: ListRules) async throws -> RemoteShelf {
    throw ListsError.illegalState("This server keeps no lists built from rules.")
  }
  public func updateRuled(shelf: RemoteShelf, name: String, rules: ListRules) async throws
    -> RemoteShelf
  { throw ListsError.illegalState("This server keeps no lists built from rules.") }
}
public protocol ServerShelfStore: Sendable {
  var sourceType: SourceType { get }
  var kind: UserListKind { get }
  var shelves: ModelFlow<[ServerShelf]> { get }
  func refresh(force: Bool) async throws
  func createShelf(name: String, items: [ReadableItem]) async throws -> String
  func createRuled(name: String, rules: ListRules) async throws -> String
  func updateRuled(listId: String, name: String, rules: ListRules) async throws
  func rename(listId: String, name: String) async throws
  func delete(listId: String) async throws
  func setInShelf(listId: String, items: [ReadableItem], inShelf: Bool) async throws
  func removeFromShelf(listId: String, itemIds: [String]) async throws
  func reorder(listId: String, orderedItemIds: [String]) async throws
  func refreshList(listId: String, force: Bool) async throws
  func setOrder(listId: String, order: UserListOrder) async throws
  func setHideFinished(listId: String, hideFinished: Bool) async throws
}
extension ServerShelfStore {
  public func refresh() async throws { try await refresh(force: false) }
  public func refreshList(listId: String) async throws {
    try await refreshList(listId: listId, force: false)
  }
  public func createShelf(name: String) async throws -> String {
    try await createShelf(name: name, items: [])
  }
}
public let ShelfRefreshCooldownMillis: Int64 = 5 * 60 * 1000
public protocol ServerListsDao: Sendable {
  associatedtype ListsObservation: AsyncSequence & Sendable
  where ListsObservation.Element == [ServerListEntity]
  associatedtype ItemsObservation: AsyncSequence & Sendable
  where ItemsObservation.Element == [ServerListItemEntity]
  func observeLists() -> ListsObservation
  func observeItems() -> ItemsObservation
  func getList(listId: String) async throws -> ServerListEntity?
  func getLists(sourceType: String, kind: String) async throws -> [ServerListEntity]
  func getItems(listId: String) async throws -> [ServerListItemEntity]
  func upsertList(list: ServerListEntity) async throws
  func replaceKind(
    sourceType: String, kind: String, lists: [ServerListEntity], items: [ServerListItemEntity])
    async throws
  func replaceItems(listId: String, itemIds: [String]) async throws
  func addItems(listId: String, itemIds: [String]) async throws
  func deleteItems(listId: String, itemIds: [String]) async throws
  func deleteList(listId: String) async throws
}
extension ServerListDao: ServerListsDao {}
private enum ShelfInput: Sendable {
  case lists([ServerListEntity])
  case items([ServerListItemEntity])
}
public final class RoomServerShelfStore<D: ServerListsDao>: ServerShelfStore {
  private let dao: D
  private let client: any ServerShelfClient
  private let now: @Sendable () -> Int64
  private let refreshCooldownMillis: Int64
  private let refreshLock = AsyncMutex()
  private let lastRefreshAttemptAt = Mutex<Int64?>(nil)
  private let listRefreshedAt = Mutex(ModelStringMap<Int64>())
  public let sourceType: SourceType
  public let kind: UserListKind
  public init(
    dao: D, client: any ServerShelfClient,
    now: @escaping @Sendable () -> Int64 = currentEpochMillis,
    refreshCooldownMillis: Int64 = ShelfRefreshCooldownMillis
  ) {
    self.dao = dao
    self.client = client
    self.now = now
    self.refreshCooldownMillis = refreshCooldownMillis
    sourceType = client.sourceType
    kind = client.kind
  }
  public var shelves: ModelFlow<[ServerShelf]> {
    mapListsFlow(
      combineListsFlows([
        mapListsFlow(dao.observeLists()) { ShelfInput.lists($0) },
        mapListsFlow(dao.observeItems()) { ShelfInput.items($0) },
      ])
    ) { [sourceType, kind] values in
      var lists: [ServerListEntity] = []
      var items = ModelStringMap<[ServerListItemEntity]>()
      for v in values {
        switch v {
        case .lists(let l): lists = l
        case .items(let rows): for row in rows { items[row.listId, default: []].append(row) }
        }
      }
      return lists.filter {
        textEquals($0.sourceType, sourceType.rawValue) && textEquals($0.kind, kind.rawValue)
      }.compactMap { $0.toModelOrNull(items: items[$0.id] ?? []) }.sorted {
        caseInsensitiveCompare($0.remote.name, $1.remote.name) < 0
      }
    }
  }
  public func refresh(force: Bool) async throws {
    try await refreshLock.withLock { [self] in
      let at = now()
      let last = lastRefreshAttemptAt.withLock { $0 }
      if !force, let last, at &- last < refreshCooldownMillis { return }
      lastRefreshAttemptAt.withLock { $0 = at }
      guard let contents = try await client.fetchShelves() else { return }
      let kept = ModelStringMap(
        try await dao.getLists(sourceType: sourceType.rawValue, kind: kind.rawValue).map {
          ($0.id, $0)
        })
      var byList = ModelStringMap<[String]>()
      for content in contents {
        let id = serverListId(sourceType, kind, content.shelf.remoteId)
        if let ids = content.itemIds {
          byList[id] = ids
        } else {
          let held = try await dao.getItems(listId: id).map(\.itemId)
          if kept[id] != nil && held.count == content.shelf.itemCount {
            byList[id] = held
          } else {
            byList[id] = try await client.fetchItems(remoteId: content.shelf.remoteId)
            listRefreshedAt.withLock { $0[id] = at }
          }
        }
      }
      let lists = contents.map { c in
        let id = serverListId(sourceType, kind, c.shelf.remoteId)
        return c.shelf.toEntity(
          id: id, sourceType: sourceType, kind: kind, kept: kept[id], atEpochMillis: at)
      }
      let items = byList.flatMap { id, ids in
        distinctText(ids).enumerated().map {
          ServerListItemEntity(listId: id, itemId: $0.element, position: $0.offset)
        }
      }
      try await dao.replaceKind(
        sourceType: sourceType.rawValue, kind: kind.rawValue, lists: lists, items: items)
    }
  }
  public func refreshList(listId: String, force: Bool) async throws {
    let at = now()
    let last = listRefreshedAt.withLock { $0[listId] }
    if !force, let last, at &- last < refreshCooldownMillis { return }
    listRefreshedAt.withLock { $0[listId] = at }
    guard let list = try await dao.getList(listId: listId) else { return }
    let ids = try await client.fetchItems(remoteId: list.remoteId)
    try await dao.replaceItems(listId: listId, itemIds: distinctText(ids))
  }
  public func reorder(listId: String, orderedItemIds: [String]) async throws {
    guard client.isOrdered, let list = try await dao.getList(listId: listId) else { return }
    var current = try await dao.getItems(listId: listId).map(\.itemId)
    let target = try fullOrder(current, orderedItemIds)
    for (index, id) in target.enumerated() {
      if textEquals(current[index], id) { continue }
      guard let from = current.firstIndex(where: { textEquals($0, id) }) else {
        throw ListsError.illegalState("Missing ordered item")
      }
      try await client.move(
        remoteId: list.remoteId, itemId: id, fromPosition: from, toPosition: index)
      current.remove(at: from)
      current.insert(id, at: index)
      try await dao.replaceItems(listId: listId, itemIds: current)
    }
  }
  public func createShelf(name: String, items: [ReadableItem]) async throws -> String {
    let shelf = try await client.createShelf(name: trimmed(name))
    let id = serverListId(sourceType, kind, shelf.remoteId)
    try await dao.upsertList(
      list: shelf.toEntity(
        id: id, sourceType: sourceType, kind: kind, kept: nil, atEpochMillis: now()))
    try await setInShelf(listId: id, items: items, inShelf: true)
    return id
  }
  public func createRuled(name: String, rules: ListRules) async throws -> String {
    let shelf = try await client.createRuled(name: trimmed(name), rules: rules)
    let id = serverListId(sourceType, kind, shelf.remoteId)
    try await dao.upsertList(
      list: shelf.toEntity(
        id: id, sourceType: sourceType, kind: kind, kept: nil, atEpochMillis: now()))
    do { try await refreshList(listId: id, force: true) } catch {
      if isCancellation(error) { throw CancellationError() }
      try Task.checkCancellation()
    }
    return id
  }
  public func updateRuled(listId: String, name: String, rules: ListRules) async throws {
    guard let list = try await dao.getList(listId: listId) else { return }
    let updated = try await client.updateRuled(
      shelf: list.toRemote(), name: trimmed(name).isEmpty ? list.name : trimmed(name), rules: rules)
    if var kept = try await dao.getList(listId: listId) {
      kept.name = updated.name
      kept.rules = updated.rules
      try await dao.upsertList(list: kept)
    }
    try await refreshList(listId: listId, force: true)
  }
  public func rename(listId: String, name: String) async throws {
    guard let list = try await dao.getList(listId: listId) else { return }
    let trimmed = trimmed(name)
    if trimmed.isEmpty || textEquals(trimmed, list.name) { return }
    let renamed = try await client.renameShelf(shelf: list.toRemote(), name: trimmed)
    if var kept = try await dao.getList(listId: listId) {
      kept.name = renamed.name
      try await dao.upsertList(list: kept)
    }
  }
  public func delete(listId: String) async throws {
    guard let list = try await dao.getList(listId: listId) else { return }
    try await client.deleteShelf(remoteId: list.remoteId)
    try await dao.deleteList(listId: listId)
  }
  public func setInShelf(listId: String, items: [ReadableItem], inShelf: Bool) async throws {
    try await changeShelf(listId, items.filter { $0.sourceType == sourceType }.map(\.id), inShelf)
  }
  public func removeFromShelf(listId: String, itemIds: [String]) async throws {
    try await changeShelf(listId, itemIds, false)
  }
  private func changeShelf(_ listId: String, _ itemIds: [String], _ onShelf: Bool) async throws {
    let ids = distinctText(itemIds)
    if ids.isEmpty { return }
    guard let list = try await dao.getList(listId: listId) else { return }
    try await client.setOnShelf(remoteId: list.remoteId, itemIds: ids, onShelf: onShelf)
    if onShelf {
      try await dao.addItems(listId: listId, itemIds: ids)
    } else {
      try await dao.deleteItems(listId: listId, itemIds: ids)
    }
  }
  public func setOrder(listId: String, order: UserListOrder) async throws {
    try await updateLocal(listId) { $0.orderMode = order.rawValue }
  }
  public func setHideFinished(listId: String, hideFinished: Bool) async throws {
    try await updateLocal(listId) { $0.hideFinished = hideFinished }
  }
  private func updateLocal(_ id: String, _ change: @Sendable (inout ServerListEntity) -> Void)
    async throws
  {
    if var kept = try await dao.getList(listId: id) {
      change(&kept)
      try await dao.upsertList(list: kept)
    }
  }
}
public func serverShelfId(_ sourceType: SourceType, _ remoteId: String) -> String {
  "\(rootLower(sourceType.rawValue)):shelf:\(remoteId)"
}
public func serverListId(_ sourceType: SourceType, _ kind: UserListKind, _ remoteId: String)
  -> String
{
  switch kind {
  case .ServerMagicShelf: "\(rootLower(sourceType.rawValue)):magic:\(remoteId)"
  case .ServerCollection: "\(rootLower(sourceType.rawValue)):collection:\(remoteId)"
  default: serverShelfId(sourceType, remoteId)
  }
}
extension ServerShelf {
  public func toUserList(_ itemsById: ModelStringMap<ReadableItem>) throws -> UserList {
    let matched = itemIds.compactMap { id in itemsById[id].map { ListsPair(id, $0) } }
    return try UserList(
      id: id, name: remote.name, description: nil, kind: kind, order: order,
      hideFinished: hideFinished, createdAtEpochMillis: 0, updatedAtEpochMillis: 0,
      lastOpenedAtEpochMillis: 0,
      entries: matched.enumerated().map { i, p in
        p.second.toUserListEntry(position: i, addedAtEpochMillis: p.second.addedAtEpochMillis ?? 0)
          .copy { $0.itemId = p.first }
      },
      server: ServerListRef(
        sourceType: sourceType, remoteId: remote.remoteId, isOwned: remote.isOwned),
      smart: decodeListRules(remote.rules).map { SmartListSpec(rules: $0) },
      startYear: remote.startYear, endYear: remote.endYear)
  }
}
public func shelfChangeFailedMessage(sourceName: String, error: any Error) -> String {
  if case ListsError.illegalState(let reason) = error, !trimmed(reason).isEmpty {
    return "\(sourceName) didn't save that: \(reason)"
  }
  return "Couldn't reach \(sourceName), so nothing changed."
}
func initialShelfOrder(_ sortField: String?) -> UserListOrder {
  sortField.map { containsIgnoringCase($0, "added") } == true ? .DateAdded : .Title
}
extension RemoteShelf {
  fileprivate func toEntity(
    id: String, sourceType: SourceType, kind: UserListKind, kept: ServerListEntity?,
    atEpochMillis: Int64
  ) -> ServerListEntity {
    ServerListEntity(
      id: id, sourceType: sourceType.rawValue, kind: kind.rawValue, remoteId: remoteId, name: name,
      icon: icon, iconType: iconType, isPublic: isPublic, isOwned: isOwned,
      remoteSortField: sortField, remoteItemCount: itemCount,
      orderMode: kind == .ServerReadingList
        ? UserListOrder.Custom.rawValue : kept?.orderMode ?? initialShelfOrder(sortField).rawValue,
      hideFinished: kept?.hideFinished ?? false, syncedAtEpochMillis: atEpochMillis, rules: rules,
      startYear: startYear, endYear: endYear)
  }
}
extension ServerListEntity {
  fileprivate func toRemote() -> RemoteShelf {
    RemoteShelf(
      remoteId: remoteId, name: name, icon: icon, iconType: iconType, isPublic: isPublic,
      isOwned: isOwned, sortField: remoteSortField, itemCount: remoteItemCount, rules: rules,
      startYear: startYear, endYear: endYear)
  }
}
extension ServerListEntity {
  func toModelOrNull(items: [ServerListItemEntity]) -> ServerShelf? {
    guard let source = SourceType(rawValue: sourceType) else { return nil }
    let kind = UserListKind(rawValue: kind) ?? .ServerShelf
    let ordered = kind == .ServerReadingList
    let savedOrder = UserListOrder(rawValue: orderMode)
    return ServerShelf(
      id: id, sourceType: source, remote: toRemote(),
      order: ordered ? .Custom : savedOrder == .Custom ? .Title : savedOrder ?? .Title,
      hideFinished: hideFinished, itemIds: items.sorted { $0.position < $1.position }.map(\.itemId),
      isOrdered: ordered, kind: kind)
  }
}
func fullOrder(_ current: [String], _ ordered: [String]) throws -> [String] {
  let held = ModelStringSet(current)
  let named = distinctText(ordered.filter(held.contains))
  let namedSet = ModelStringSet(named)
  var index = 0
  return try current.map { id in
    if !namedSet.contains(id) { return id }
    guard index < named.count else { throw ListsError.illegalState("ArrayDeque is empty.") }
    defer { index += 1 }
    return named[index]
  }
}
public final class ServerListStores: Sendable {
  public let all: [any ServerShelfStore]
  public init(all: [any ServerShelfStore]) { self.all = all }
  public func forList(_ list: UserList) -> (any ServerShelfStore)? {
    forKind(list.server?.sourceType, list.kind)
  }
  public func forKind(_ sourceType: SourceType?, _ kind: UserListKind) -> (any ServerShelfStore)? {
    all.first { $0.sourceType == sourceType && $0.kind == kind }
  }
  public func forNewList(_ sourceType: SourceType?) -> (any ServerShelfStore)? {
    all.first {
      $0.sourceType == sourceType && ($0.kind == .ServerShelf || $0.kind == .ServerReadingList)
    }
  }
  public var lists: ModelFlow<[ServerShelf]> {
    mapListsFlow(combineListsFlows(all.map(\.shelves))) { $0.flatMap { $0 } }
  }
}
