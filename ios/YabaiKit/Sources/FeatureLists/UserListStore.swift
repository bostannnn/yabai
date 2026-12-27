import CoreDatabase
import CoreModel

public protocol UserListStore: Sendable {
  var lists: ModelFlow<[UserList]> { get }
  var finishedLists: ModelFlow<[FinishedList]> { get }
  func createList(name: String, items: [ReadableItem]) async throws -> String
  func createSmartList(name: String, spec: SmartListSpec, order: UserListOrder) async throws
    -> String
  func updateSmartList(listId: String, name: String, spec: SmartListSpec, order: UserListOrder)
    async throws
  func updateDetails(listId: String, name: String, description: String?) async throws
  func setOrder(listId: String, order: UserListOrder) async throws
  func setHideFinished(listId: String, hideFinished: Bool) async throws
  func setKeepNextDownloaded(listId: String, keep: Bool) async throws
  func addItems(listId: String, items: [ReadableItem]) async throws
  func restoreEntries(list: UserList, removed: [UserListEntry]) async throws
  func removeItems(listId: String, itemIds: [String]) async throws
  func reorder(listId: String, orderedItemIds: [String]) async throws
  func deleteList(listId: String) async throws
  func markOpened(listId: String) async throws
  func recordFinished(finished: FinishedList) async throws
}
extension UserListStore {
  public func createList(name: String) async throws -> String {
    try await createList(name: name, items: [])
  }
  public func createSmartList(name: String, spec: SmartListSpec) async throws -> String {
    try await createSmartList(name: name, spec: spec, order: .DateAdded)
  }
}
public protocol UserListsDao: Sendable {
  associatedtype ListsObservation: AsyncSequence & Sendable
  where ListsObservation.Element == [UserListEntity]
  associatedtype EntriesObservation: AsyncSequence & Sendable
  where EntriesObservation.Element == [UserListEntryEntity]
  associatedtype FinishedObservation: AsyncSequence & Sendable
  where FinishedObservation.Element == [FinishedListEntity]
  func observeLists() -> ListsObservation
  func observeEntries() -> EntriesObservation
  func observeFinishedLists() -> FinishedObservation
  func getList(listId: String) async throws -> UserListEntity?
  func upsertList(list: UserListEntity) async throws
  func insertListIfMissing(list: UserListEntity) async throws
  func restoreEntries(
    listId: String, removed: [UserListEntryEntity], positions: ModelStringMap<Int>, atEpochMillis: Int64
  ) async throws
  func addEntries(listId: String, entries: [UserListEntryEntity], atEpochMillis: Int64) async throws
  func deleteEntries(listId: String, itemIds: [String]) async throws
  func deleteAllEntries(listId: String) async throws
  func reorder(listId: String, orderedItemIds: [String], atEpochMillis: Int64) async throws
  func deleteList(listId: String) async throws
  func markOpened(listId: String, atEpochMillis: Int64) async throws
  func insertFinishedList(finished: FinishedListEntity) async throws
}
extension UserListDao: UserListsDao {}
private enum UserListsInput: Sendable {
  case lists([UserListEntity])
  case entries([UserListEntryEntity])
}
public final class RoomUserListStore<D: UserListsDao>: UserListStore {
  private let dao: D
  private let now: @Sendable () -> Int64
  public init(dao: D, now: @escaping @Sendable () -> Int64 = currentEpochMillis) {
    self.dao = dao
    self.now = now
  }
  public var lists: ModelFlow<[UserList]> {
    let combined = mapListsFlow(
      combineListsFlows([
        mapListsFlow(dao.observeLists()) { UserListsInput.lists($0) },
        mapListsFlow(dao.observeEntries()) { UserListsInput.entries($0) },
      ])
    ) { values in
      var lists: [UserListEntity] = []
      var entries = ModelStringMap<[UserListEntryEntity]>()
      for v in values {
        switch v {
        case .lists(let l): lists = l
        case .entries(let es): for e in es { entries[e.listId, default: []].append(e) }
        }
      }
      return try lists.map { try $0.toModel(entries: entries[$0.id] ?? []) }
    }
    return ModelFlow { [dao, now] in
      AsyncThrowingStream { c in
        let task = Task { @concurrent in
          do {
            try await dao.insertListIfMissing(list: wantToReadList(now()))
            for try await value in combined {
              try Task.checkCancellation()
              c.yield(value)
            }
            c.finish()
          } catch { c.finish(throwing: error) }
        }
        c.onTermination = { _ in task.cancel() }
      }
    }
  }
  public func createList(name: String, items: [ReadableItem]) async throws -> String {
    let at = now()
    let id = UserListIds.newId()
    try await dao.upsertList(
      list: UserListEntity(
        id: id, name: trimmed(name), description: nil, kind: UserListKind.User.rawValue,
        orderMode: UserListOrder.Custom.rawValue, hideFinished: false, createdAtEpochMillis: at,
        updatedAtEpochMillis: at, lastOpenedAtEpochMillis: 0))
    if !items.isEmpty {
      try await dao.addEntries(
        listId: id, entries: items.map { $0.toListEntity(at) }, atEpochMillis: at)
    }
    return id
  }
  public func createSmartList(name: String, spec: SmartListSpec, order: UserListOrder) async throws
    -> String
  {
    let at = now()
    let id = UserListIds.newId()
    try await dao.upsertList(
      list: UserListEntity(
        id: id, name: trimmed(name), description: nil, kind: UserListKind.Smart.rawValue,
        orderMode: order.rawValue, hideFinished: false, createdAtEpochMillis: at,
        updatedAtEpochMillis: at, lastOpenedAtEpochMillis: 0, smartFilter: spec.encode()))
    return id
  }
  private func updateList(_ id: String, _ change: @Sendable (inout UserListEntity) -> Void)
    async throws
  {
    guard var row = try await dao.getList(listId: id) else { return }
    change(&row)
    row.updatedAtEpochMillis = now()
    try await dao.upsertList(list: row)
  }
  public func updateSmartList(
    listId: String, name: String, spec: SmartListSpec, order: UserListOrder
  ) async throws {
    try await updateList(listId) {
      if !trimmed(name).isEmpty { $0.name = trimmed(name) }
      $0.smartFilter = spec.encode()
      $0.orderMode = order.rawValue
    }
  }
  public func updateDetails(listId: String, name: String, description: String?) async throws {
    try await updateList(listId) {
      if !trimmed(name).isEmpty { $0.name = trimmed(name) }
      $0.description = description.map(trimmed).flatMap { $0.isEmpty ? nil : $0 }
    }
  }
  public func setOrder(listId: String, order: UserListOrder) async throws {
    try await updateList(listId) { $0.orderMode = order.rawValue }
  }
  public func setHideFinished(listId: String, hideFinished: Bool) async throws {
    try await updateList(listId) { $0.hideFinished = hideFinished }
  }
  public func setKeepNextDownloaded(listId: String, keep: Bool) async throws {
    try await updateList(listId) { $0.keepNextDownloaded = keep }
  }
  public func addItems(listId: String, items: [ReadableItem]) async throws {
    let at = now()
    try await dao.addEntries(
      listId: listId, entries: items.map { $0.toListEntity(at) }, atEpochMillis: at)
  }
  public func restoreEntries(list: UserList, removed: [UserListEntry]) async throws {
    try await dao.restoreEntries(
      listId: list.id, removed: removed.map { $0.toEntity(listId: list.id) },
      positions: ModelStringMap(list.entries.map { ($0.itemId, $0.position) }), atEpochMillis: now())
  }
  public func removeItems(listId: String, itemIds: [String]) async throws {
    try await dao.deleteEntries(listId: listId, itemIds: itemIds)
  }
  public func reorder(listId: String, orderedItemIds: [String]) async throws {
    try await dao.reorder(listId: listId, orderedItemIds: orderedItemIds, atEpochMillis: now())
  }
  public func deleteList(listId: String) async throws {
    if textEquals(listId, UserListIds.WantToRead) {
      try await dao.deleteAllEntries(listId: listId)
    } else {
      try await dao.deleteList(listId: listId)
    }
  }
  public func markOpened(listId: String) async throws {
    try await dao.markOpened(listId: listId, atEpochMillis: now())
  }
  public var finishedLists: ModelFlow<[FinishedList]> {
    mapListsFlow(dao.observeFinishedLists()) { $0.map { $0.toModel() } }
  }
  public func recordFinished(finished: FinishedList) async throws {
    try await dao.insertFinishedList(finished: finished.toEntity())
  }
}
func wantToReadList(_ at: Int64) -> UserListEntity {
  UserListEntity(
    id: UserListIds.WantToRead, name: "Want to read", description: nil,
    kind: UserListKind.WantToRead.rawValue, orderMode: UserListOrder.DateAdded.rawValue,
    hideFinished: false, createdAtEpochMillis: at, updatedAtEpochMillis: at,
    lastOpenedAtEpochMillis: 0)
}
extension ReadableItem {
  fileprivate func toListEntity(_ at: Int64) -> UserListEntryEntity {
    toUserListEntry(position: 0, addedAtEpochMillis: at).toEntity(listId: "")
  }
}
extension UserListEntry {
  func toEntity(listId: String) -> UserListEntryEntity {
    UserListEntryEntity(
      listId: listId, itemId: itemId, position: position, addedAtEpochMillis: addedAtEpochMillis,
      sourceType: sourceType.rawValue, libraryId: libraryId, itemTitle: title,
      itemPrimaryText: primaryText, itemSecondaryText: secondaryText, coverUrl: coverUrl,
      itemKind: kind.rawValue, format: format.rawValue)
  }
}
extension UserListEntity {
  func toModel(entries: [UserListEntryEntity]) throws -> UserList {
    try UserList(
      id: id, name: name, description: description, kind: UserListKind(rawValue: kind) ?? .User,
      order: UserListOrder(rawValue: orderMode) ?? .Custom, hideFinished: hideFinished,
      createdAtEpochMillis: createdAtEpochMillis, updatedAtEpochMillis: updatedAtEpochMillis,
      lastOpenedAtEpochMillis: lastOpenedAtEpochMillis,
      entries: entries.sorted { $0.position < $1.position }.compactMap { $0.toModel() },
      keepNextDownloaded: keepNextDownloaded, smart: decodeSmartListSpec(smartFilter))
  }
}
extension UserListEntryEntity {
  fileprivate func toModel() -> UserListEntry? {
    guard let source = SourceType(rawValue: sourceType), let format = FormatType(rawValue: format)
    else { return nil }
    return UserListEntry(
      itemId: itemId, position: position, addedAtEpochMillis: addedAtEpochMillis,
      sourceType: source, libraryId: libraryId, title: itemTitle, primaryText: itemPrimaryText,
      secondaryText: itemSecondaryText, coverUrl: coverUrl,
      kind: ReadableItemKind(rawValue: itemKind) ?? .BOOK, format: format)
  }
}
extension FinishedListEntity {
  fileprivate func toModel() -> FinishedList {
    FinishedList(
      id: id, listId: listId, name: name, startedAtEpochMillis: startedAtEpochMillis,
      finishedAtEpochMillis: finishedAtEpochMillis, bookCount: bookCount, seriesCount: seriesCount,
      readMillis: readMillis, itemIds: itemIds.components(separatedBy: "\n").filter { !$0.isEmpty })
  }
}
extension FinishedList {
  fileprivate func toEntity() -> FinishedListEntity {
    FinishedListEntity(
      id: id, listId: listId, name: name, startedAtEpochMillis: startedAtEpochMillis,
      finishedAtEpochMillis: finishedAtEpochMillis, bookCount: bookCount, seriesCount: seriesCount,
      readMillis: readMillis, itemIds: itemIds.joined(separator: "\n"))
  }
}
