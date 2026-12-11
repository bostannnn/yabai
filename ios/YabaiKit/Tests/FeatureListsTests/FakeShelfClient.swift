import CoreModel
import Synchronization

@testable import FeatureLists

struct ListsMove: Hashable, Sendable {
  var item: String
  var from: Int
  var to: Int
}
final class FakeShelfClient: ServerShelfClient {
  let sourceType = SourceType.GRIMMORY
  let isOrdered: Bool
  let kind: UserListKind
  let initialRules: ListRules?
  init(isOrdered: Bool = false, kind: UserListKind? = nil, rules: ListRules? = nil) {
    self.isOrdered = isOrdered
    self.kind = kind ?? (isOrdered ? .ServerReadingList : .ServerShelf)
    initialRules = rules
  }
  struct State: Sendable {
    var itemsByShelf: ModelStringMap<[String]> = [:]
    var itemFetches: Int = 0
    var moves: [ListsMove] = []
    var shelves: [RemoteShelfContents] = []
    var connected: Bool = true
    var failFetch: Bool = false
    var failWrites: Bool = false
    var failMembership: Bool = false
    var fetchCount: Int = 0
    var membershipCalls: [ListsPair<ListsPair<String, [String]>, Bool>] = []
    var renamed: [RemoteShelf] = []
    var deleted: [String] = []
    var nextId: Int = 100
    var created: ListRules? = nil
    var failItemFetch: Bool = false
  }
  let state = Mutex(State())
  var itemsByShelf: ModelStringMap<[String]> {
    get { state.withLock { $0.itemsByShelf } }
    set { state.withLock { $0.itemsByShelf = newValue } }
  }
  var itemFetches: Int {
    get { state.withLock { $0.itemFetches } }
    set { state.withLock { $0.itemFetches = newValue } }
  }
  var moves: [ListsMove] {
    get { state.withLock { $0.moves } }
    set { state.withLock { $0.moves = newValue } }
  }
  var shelves: [RemoteShelfContents] {
    get { state.withLock { $0.shelves } }
    set { state.withLock { $0.shelves = newValue } }
  }
  var connected: Bool {
    get { state.withLock { $0.connected } }
    set { state.withLock { $0.connected = newValue } }
  }
  var failFetch: Bool {
    get { state.withLock { $0.failFetch } }
    set { state.withLock { $0.failFetch = newValue } }
  }
  var failWrites: Bool {
    get { state.withLock { $0.failWrites } }
    set { state.withLock { $0.failWrites = newValue } }
  }
  var failMembership: Bool {
    get { state.withLock { $0.failMembership } }
    set { state.withLock { $0.failMembership = newValue } }
  }
  var fetchCount: Int {
    get { state.withLock { $0.fetchCount } }
    set { state.withLock { $0.fetchCount = newValue } }
  }
  var membershipCalls: [ListsPair<ListsPair<String, [String]>, Bool>] {
    get { state.withLock { $0.membershipCalls } }
    set { state.withLock { $0.membershipCalls = newValue } }
  }
  var renamed: [RemoteShelf] {
    get { state.withLock { $0.renamed } }
    set { state.withLock { $0.renamed = newValue } }
  }
  var deleted: [String] {
    get { state.withLock { $0.deleted } }
    set { state.withLock { $0.deleted = newValue } }
  }
  var nextId: Int {
    get { state.withLock { $0.nextId } }
    set { state.withLock { $0.nextId = newValue } }
  }
  var created: ListRules? {
    get { state.withLock { $0.created } }
    set { state.withLock { $0.created = newValue } }
  }
  var failItemFetch: Bool {
    get { state.withLock { $0.failItemFetch } }
    set { state.withLock { $0.failItemFetch = newValue } }
  }
  func fetchShelves() async throws -> [RemoteShelfContents]? {
    try state.withLock { s in
      s.fetchCount += 1
      if s.failFetch { throw ListsError.illegalState("Grimmory is offline.") }
      return s.connected ? s.shelves : nil
    }
  }
  func createShelf(name: String) async throws -> RemoteShelf {
    try state.withLock { s in
      if s.failWrites { throw ListsError.illegalState("Refused.") }
      defer { s.nextId += 1 }
      return RemoteShelf(remoteId: String(s.nextId), name: name)
    }
  }
  func renameShelf(shelf: RemoteShelf, name: String) async throws -> RemoteShelf {
    try state.withLock { s in
      if s.failWrites { throw ListsError.illegalState("Refused.") }
      s.renamed.append(shelf)
      return shelf.copy { $0.name = name }
    }
  }
  func deleteShelf(remoteId: String) async throws {
    try state.withLock { s in
      if s.failWrites { throw ListsError.illegalState("Refused.") }
      s.deleted.append(remoteId)
    }
  }
  func fetchItems(remoteId: String) async throws -> [String] {
    try state.withLock { s in
      s.itemFetches += 1
      if s.failItemFetch { throw ListsError.illegalState("Offline") }
      return s.itemsByShelf[remoteId] ?? []
    }
  }
  func move(remoteId: String, itemId: String, fromPosition: Int, toPosition: Int) async throws {
    try state.withLock { s in
      if s.failWrites { throw ListsError.illegalState("Refused.") }
      s.moves.append(ListsMove(item: itemId, from: fromPosition, to: toPosition))
      if var ids = s.itemsByShelf[remoteId] {
        if let i = ids.firstIndex(where: { textEquals($0, itemId) }) { ids.remove(at: i) }
        ids.insert(itemId, at: toPosition)
        s.itemsByShelf[remoteId] = ids
      }
    }
  }
  func setOnShelf(remoteId: String, itemIds: [String], onShelf: Bool) async throws {
    try state.withLock { s in
      if s.failWrites || s.failMembership { throw ListsError.illegalState("Refused.") }
      s.membershipCalls.append(ListsPair(ListsPair(remoteId, itemIds), onShelf))
    }
  }
  func createRuled(name: String, rules: ListRules) async throws -> RemoteShelf {
    created = rules
    return RemoteShelf(remoteId: "6", name: name, rules: rules.encode())
  }
}
