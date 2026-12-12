import CoreModel
import FeatureJournal
import FeatureLists
import Observation

extension FinishedList {
  func toJournal(_ items: ModelStringMap<ReadableItem>) -> JournalFinishedList {
    JournalFinishedList(
      id: id, name: name, startedAtEpochMillis: startedAtEpochMillis,
      finishedAtEpochMillis: finishedAtEpochMillis, bookCount: bookCount, seriesCount: seriesCount,
      readMillis: readMillis, books: itemIds.compactMap { items[$0] })
  }
}

extension AppListsViewModel {
  public func journalFinishedLists(_ ui: AppUiState) -> [JournalFinishedList] {
    guard let kept = finishedLists, !kept.isEmpty else { return [] }
    let items = catalogData?.itemsById ?? ui.items.byIdOf(kept)
    return kept.map { $0.toJournal(items) }
  }
}

/// One instance for the Finished overlay. Save dismissal for the current book, never the transient card.
@MainActor @Observable public final class ListFinishedOverFinished {
  private let model: AppListsViewModel
  private var card: FinishedList?
  private var current: UserList?
  private var itemKey: [UInt16]?
  private var lastKept: [FinishedList]?
  @ObservationIgnored private var catalogID: CatalogListIdentity?
  @ObservationIgnored private var items = ModelStringMap<ReadableItem>()
  public private(set) var dismissed: Bool
  public private(set) var shown: JournalFinishedList?
  public var canDelete: Bool { current != nil }

  public init(model: AppListsViewModel, dismissed: Bool = false) {
    self.model = model
    self.dismissed = dismissed
  }

  public func update(_ ui: AppUiState, finishedItem: ReadableItem, now: () -> Int64 = currentEpochMillis) {
    let id = finishedItem.id
    guard let context = ui.readerListContext, context.itemIds.contains(where: { textEquals($0, id) }) else {
      itemKey = nil
      current = nil
      lastKept = nil
      card = nil
      dismissed = false
      shown = nil
      return
    }
    let key = textKey(id)
    let list = model.lists.first { textEquals($0.id, context.listId) }
    let kept = model.finishedLists
    let changed = key != itemKey || list != current || kept != lastKept
    if key != itemKey {
      if itemKey != nil { dismissed = false }
      itemKey = key
      card = nil
    }
    current = list
    lastKept = kept
    if catalogID !== ui.itemsIdentity {
      catalogID = ui.itemsIdentity
      items = ModelStringMap(ui.items.map { ($0.id, $0) })
    }
    if changed, card == nil, let list, let kept, !kept.alreadyKeeps(list),
      list.isReadToTheEnd(id, items, ui.progressByItemId)
    {
      let finished = list.toFinishedList(items, ui.journalSnapshot.sessions, nowEpochMillis: now())
      card = finished
      model.recordFinished(finished)
    }
    shown = dismissed ? nil : card?.toJournal(items)
  }

  public func done() { dismissed = true; shown = nil }
  public func deleteList() {
    guard let current else { return }
    model.deleteList(current)
    done()
  }
}
