import CoreModel
import FeatureLibrary

/// One identity per prepared lookup. Observers track replacements without comparing every item.
package final class ListsItemLookup: Sendable {
  package let itemsById: ModelStringMap<ReadableItem>
  package init(_ itemsById: ModelStringMap<ReadableItem>) { self.itemsById = itemsById }
}

/// The shared, catalog-wide pass. Disconnected shelves may still supply a collection series ID.
public struct ListCatalogBooks: Sendable {
  public let itemsById: ModelStringMap<ReadableItem>
  public let stored: [UserList]
  public let finished: FinishedBooks
  public let stalled: UserList
  public let shelves: [UserList]

  public init(
    stored: [UserList], storedShelves: [ServerShelf], items: [ReadableItem],
    progress: ModelStringMap<ItemProgressSummary>, onDevice: ModelStringSet,
    connected: ModelOrderedSet<SourceType>, previous: Self? = nil
  ) throws {
    let now = currentEpochMillis()
    var finished = try finishedBooks(items, progress, nowEpochMillis: now)
    var byId = try listItemsById(items, storedShelves)
    for (id, series) in finished.seriesById { byId[id] = series }
    itemsById = byId
    let lists = try stored.withSmartBooks(items, progress, onDevice: onDevice)
    let stalled = stalledList(items, progress, nowEpochMillis: now)
    let shelves = try storedShelves.filter { connected.contains($0.sourceType) }.map { try $0.toUserList(byId) }

    // Shelf conversion and smart lists produce new arrays even for unchanged membership.
    // On refresh, share equal buffers after one comparison on the preparation task.
    guard let previous else {
      self.stored = lists
      self.finished = finished
      self.stalled = stalled
      self.shelves = shelves
      return
    }
    let old = ModelStringMap((previous.stored + [previous.stalled, previous.finished.list] + previous.shelves).map {
      ($0.id, $0.entries)
    })
    func reuse(_ list: UserList) -> UserList {
      guard let entries = old[list.id], entries == list.entries else { return list }
      return list.copy { $0.entries = entries }
    }
    self.stored = lists.map(reuse)
    self.stalled = reuse(stalled)
    finished.list = reuse(finished.list)
    self.finished = finished
    self.shelves = shelves.map(reuse)
  }
}
