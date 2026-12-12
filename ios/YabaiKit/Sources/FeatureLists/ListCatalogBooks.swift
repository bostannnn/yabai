import CoreModel
import FeatureLibrary

/// The shared, catalog-wide pass. Disconnected shelves may still supply a collection series ID.
public struct ListCatalogBooks: Sendable {
  public let itemsById: ModelStringMap<ReadableItem>
  public let stored: [UserList]
  public let stalled: UserList
  public let shelves: [UserList]

  public init(
    stored: [UserList], storedShelves: [ServerShelf], items: [ReadableItem],
    progress: ModelStringMap<ItemProgressSummary>, onDevice: ModelStringSet,
    connected: ModelOrderedSet<SourceType>
  ) throws {
    let byId = try listItemsById(items, storedShelves)
    itemsById = byId
    self.stored = try stored.withSmartBooks(items, progress, onDevice: onDevice)
    stalled = stalledList(items, progress, nowEpochMillis: currentEpochMillis())
    shelves = try storedShelves.filter { connected.contains($0.sourceType) }.map { try $0.toUserList(byId) }
  }
}
