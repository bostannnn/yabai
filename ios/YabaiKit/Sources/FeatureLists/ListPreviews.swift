import CoreModel
import FeatureLibrary

/// Only the current catalog's previews live here. Selection and scrolling never touch this cache.
@MainActor final class ListPreviews {
  private struct Preview: Hashable, Sendable {
    let covers: [UserListEntry]
    var positions: ModelStringMap<Int>?
    var read: Int

    func resolve(_ lookup: ListsItemLookup) -> [ReadableItem] {
      covers.map { lookup.itemsById[$0.itemId] ?? $0.asReadableItem() }
    }
  }

  private var kept = ModelStringMap<Preview>()
  private var progress = ModelStringMap<ItemProgressSummary>()

  // The catalog and fold are unchanged. Only the four selected slots can affect each tile.
  func replacingCovers(
    in previous: ModelStringMap<ListPresentation>, lookup: ListsItemLookup,
    caption: (UserList, Int) -> String
  ) -> ModelStringMap<ListPresentation>? {
    var tiles = previous
    var changed = false
    for (id, cached) in kept {
      let covers = cached.resolve(lookup)
      guard let old = previous[id], old.coverItems != covers else { continue }
      changed = true
      tiles[id] = ListPresentation(list: old.list, coverItems: covers, fraction: old.fraction,
                                   tileCaption: caption(old.list, cached.read))
    }
    return changed ? tiles : nil
  }

  func refresh(
    catalog: ListsCatalog, hidden: [UserList], lookup: ListsItemLookup,
    previous: ModelStringMap<ListPresentation>, caption: (UserList, Int) -> String
  ) -> ModelStringMap<ListPresentation> {
    let changed = changedFinishedIDs(catalog.progressByItemId)
    progress = catalog.progressByItemId
    var next = ModelStringMap<Preview>()
    var tiles = ModelStringMap<ListPresentation>()
    let expanded = ModelStringSet(hidden.map(\.id))
    for list in catalog.listsOf(.All) where !catalog.isLeftOut(list) || expanded.contains(list.id) {
      let old = previous[list.id]
      var preview: Preview
      let sameOrder = old?.list.order == list.order && old?.list.entries == list.entries
      if sameOrder, let cached = kept[list.id] {
        preview = cached
        if old?.list.kind != list.kind ||
          (!changed.isEmpty && list.entries.contains { changed.contains($0.itemId) }) {
          preview.read = list.finishedForTile(progress)
        }
      } else {
        preview = Preview(covers: Array(list.sortedEntries().prefix(4)), read: list.finishedForTile(progress))
      }
      next[list.id] = preview
      let covers = preview.resolve(lookup)
      if sameOrder, let old, UserList.sameListFields(old.list, list),
        kept[list.id]?.read == preview.read, old.coverItems == covers {
        tiles[list.id] = ListPresentation(list: list, coverItems: old.coverItems,
                                          fraction: old.fraction, tileCaption: old.tileCaption)
      } else {
        tiles[list.id] = ListPresentation(
          list: list, coverItems: covers, fraction: list.readFraction(read: preview.read),
          tileCaption: caption(list, preview.read))
      }
    }
    kept = next
    return tiles
  }

  private func changedFinishedIDs(_ current: ModelStringMap<ItemProgressSummary>) -> ModelStringSet {
    guard !kept.isEmpty, current != progress else { return [] }
    var changed = ModelStringSet()
    for (id, value) in progress where value.isFinished && current[id]?.isFinished != true {
      changed.insert(id)
    }
    for (id, value) in current where value.isFinished && progress[id]?.isFinished != true {
      changed.insert(id)
    }
    return changed
  }

  func position(of id: String, in list: UserList, tile: ListPresentation?) -> Int {
    // A duplicate list ID can refer to a different list than the last tile.
    guard tile?.list.order == list.order, tile?.list.entries == list.entries else {
      return (list.sortedEntries().firstIndex { textEquals($0.itemId, id) } ?? -1) + 1
    }
    if kept[list.id]?.positions == nil {
      kept[list.id]?.positions = ModelStringMap(
        list.sortedEntries().enumerated().lazy.map { ($0.element.itemId, $0.offset + 1) },
        uniquingKeysWith: { first, _ in first })
    }
    return kept[list.id]?.positions?[id] ?? 0
  }
}
