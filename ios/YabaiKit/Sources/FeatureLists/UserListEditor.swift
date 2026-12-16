import CoreModel
import FeatureLibrary
import Observation
import SwiftUI
import YabaiUI

@MainActor @Observable public final class UserListEditorState {
  public private(set) var draft: UserListDraft
  public private(set) var rows: [Row] = []
  public var confirmDelete = false
  public let canDelete: Bool, canReorder: Bool, showsBooks: Bool
  public let serverName: String?
  public let orders: [UserListOrder]
  public private(set) var orderLine = ""
  public var noun: String {
    draft.kind == .ServerCollection
      ? "collection" : serverName == nil ? "list" : canReorder ? "reading list" : "shelf"
  }
  public var canSave: Bool { !trimmed(draft.name).isEmpty }
  public var deleteLine: String {
    if let serverName {
      "This also deletes the \(noun) from \(serverName). The books will stay in your library."
    } else {
      "The books will stay in your library."
    }
  }
  public struct Row: Identifiable {
    public var id: [UInt16] { textKey(itemId) }
    public let itemId: String, title: String, line: String
    public let item: ReadableItem?
    public let index: Int
  }
  @ObservationIgnored private var entriesById: ModelStringMap<UserListEntry>
  @ObservationIgnored private var itemsById: ModelStringMap<ReadableItem>
  @ObservationIgnored public var onDraftChange: (UserListDraft) -> Void
  public let reorder: AppReorderState
  public init(
    draft: UserListDraft, entriesById: ModelStringMap<UserListEntry>,
    itemsById: ModelStringMap<ReadableItem>,
    canDelete: Bool, orders: [UserListOrder] = UserListOrder.allCases, serverName: String? = nil,
    canReorder: Bool? = nil, showsBooks: Bool = true,
    onDraftChange: @escaping (UserListDraft) -> Void
  ) {
    self.draft = draft
    self.entriesById = entriesById
    self.itemsById = itemsById
    self.canDelete = canDelete
    self.orders = orders
    self.serverName = serverName
    self.canReorder = canReorder ?? (serverName == nil)
    self.showsBooks = showsBooks
    self.onDraftChange = onDraftChange
    reorder = AppReorderState { _, _ in }
    reorder.onMove = { [weak self] from, to in self?.move(from: from, to: to) }
    rebuild()
  }
  public struct Snapshot: Codable, Sendable {
    public var listId: String
    public var name: String
    public var description: String
    public var order: String
    public var itemIds: [String]
    public var removedItemIds: [String]
    public var kind: String
  }
  public func save() -> Snapshot {
    Snapshot(
      listId: draft.listId, name: draft.name, description: draft.description,
      order: draft.order.rawValue,
      itemIds: draft.itemIds, removedItemIds: Array(draft.removedItemIds), kind: draft.kind.rawValue
    )
  }
  public static func restoreDraft(_ saved: Snapshot) -> UserListDraft {
    UserListDraft(
      listId: saved.listId, name: saved.name, description: saved.description,
      order: UserListOrder(rawValue: saved.order) ?? .Custom, itemIds: saved.itemIds,
      removedItemIds: ModelStringSet(saved.removedItemIds),
      kind: UserListKind(rawValue: saved.kind) ?? .User)
  }
  public func update(
    draft: UserListDraft, entriesById: ModelStringMap<UserListEntry>,
    itemsById: ModelStringMap<ReadableItem>
  ) {
    guard self.draft != draft || self.entriesById != entriesById || self.itemsById != itemsById
    else { return }
    self.draft = draft
    self.entriesById = entriesById
    self.itemsById = itemsById
    rebuild()
  }
  private func change(_ update: (inout UserListDraft) -> Void) {
    update(&draft)
    rebuild()
    onDraftChange(draft)
  }
  public func rename(_ name: String) { change { $0.name = name } }
  public func describe(_ description: String) { change { $0.description = description } }
  public func setOrder(_ order: UserListOrder) { change { $0.order = order } }
  public func move(from: Int, to: Int) {
    guard canReorder, showsBooks, draft.itemIds.indices.contains(from), draft.itemIds.indices.contains(to), from != to else { return }
    change {
      $0.itemIds = $0.itemIds.movedItem(fromIndex: from, toIndex: to)
      $0.order = .Custom
    }
  }
  public func remove(_ id: String) {
    guard showsBooks, draft.itemIds.contains(where: { textEquals($0, id) }) else { return }
    change {
      $0.itemIds.removeAll { textEquals($0, id) }
      $0.removedItemIds.insert(id)
    }
  }
  public func requestDelete() { if canDelete { confirmDelete = true } }
  public func delete(_ onDelete: () -> Void) {
    guard canDelete, confirmDelete else { return }
    confirmDelete = false
    onDelete()
  }
  public func menu(index: Int) -> [AppContextAction] {
    guard canReorder, draft.itemIds.indices.contains(index) else { return [] }
    var result: [AppContextAction] = []
    if index > 0 {
      result.append(.init(id: "up", title: "Move up", icon: .ArrowUpward) { self.move(from: index, to: index - 1) })
      result.append(.init(id: "top", title: "Move to the top", icon: .VerticalAlignTop) { self.move(from: index, to: 0) })
    }
    if index < draft.itemIds.count - 1 {
      result.append(.init(id: "down", title: "Move down", icon: .ArrowDownward) { self.move(from: index, to: index + 1) })
    }
    return result
  }
  private func rebuild() {
    rows = draft.itemIds.enumerated().map { index, id in
      let entry = entriesById[id]
      return Row(
        itemId: id, title: itemsById[id]?.libraryBookTitle() ?? entry?.title ?? id,
        line: entry?.secondaryText ?? entry?.primaryText.flatMap {
          textEquals($0, entry?.title ?? "") ? nil : $0
        } ?? "",
        item: itemsById[id] ?? entry?.asReadableItem(), index: index)
    }
    if let serverName {
      orderLine =
        canReorder
        ? "In \(serverName)'s order, saved there with Done. Read next follows it when you open a book from it."
        : "\(serverName) keeps no order for a \(noun), so this one is kept on this device. Read next follows each book's series."
    } else {
      orderLine =
        draft.order == .Custom
        ? "Numbered, and Read next follows the list when you open a book from it."
        : "Read next follows each book's series."
    }
  }
}
