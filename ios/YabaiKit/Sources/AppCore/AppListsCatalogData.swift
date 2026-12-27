import CoreModel
import FeatureLibrary
import FeatureLists

public final class ListsCatalogData: Sendable {
  private let inputs: ListsCatalogInputs
  fileprivate let books: ListCatalogBooks
  package let lookup: ListsItemLookup
  public var itemsById: ModelStringMap<ReadableItem> { lookup.itemsById }
  public var stored: [UserList] { books.stored }
  public var finished: FinishedBooks { books.finished }
  public var stalled: UserList { books.stalled }
  public var shelves: [UserList] { books.shelves }

  fileprivate init(inputs: ListsCatalogInputs, books: ListCatalogBooks) {
    self.inputs = inputs
    self.books = books
    lookup = ListsItemLookup(books.itemsById)
  }
  public func isFor(_ other: ListsCatalogInputs) -> Bool { inputs.isSameAs(other) }
}

/// SwiftUI task key. Keep the buffers alive for the identity comparison, never their addresses.
public struct ListsCatalogInputs: Sendable, Equatable {
  let stored: [UserList]
  let storedShelves: [ServerShelf]?
  let items: [ReadableItem]
  let progress: ModelStringMap<ItemProgressSummary>
  let onDevice: ModelStringSet
  let connected: ModelOrderedSet<SourceType>
  private let itemsID, progressID, deviceID: CatalogListIdentity

  public init(stored: [UserList], storedShelves: [ServerShelf]?, uiState: AppUiState) {
    self.stored = stored
    self.storedShelves = storedShelves
    items = uiState.items
    itemsID = uiState.itemsIdentity
    progress = uiState.progressByItemId
    progressID = uiState.progressIdentity
    onDevice = uiState.locallyAvailableRemoteItemIds
    deviceID = uiState.onDeviceIdentity
    connected = connectedListServers(uiState)
  }

  public func isSameAs(_ other: Self) -> Bool {
    guard sharesCatalogStorage(stored, other.stored), itemsID === other.itemsID,
      progressID === other.progressID, deviceID === other.deviceID, connected == other.connected
    else { return false }
    switch (storedShelves, other.storedShelves) {
    case (nil, nil): return true
    case (let a?, let b?): return sharesCatalogStorage(a, b)
    default: return false
    }
  }

  public static func == (lhs: Self, rhs: Self) -> Bool { lhs.isSameAs(rhs) }

  public func catalogData() throws -> ListsCatalogData {
    try catalogData(previous: nil)
  }

  private func catalogData(previous: ListCatalogBooks?) throws -> ListsCatalogData {
    try ListsCatalogData(inputs: self, books: ListCatalogBooks(
      stored: stored, storedShelves: storedShelves ?? [], items: items, progress: progress,
      onDevice: onDevice, connected: connected, previous: previous))
  }

  @concurrent fileprivate func compute(previous: ListCatalogBooks?) async throws -> ListsCatalogData {
    try Task.checkCancellation()
    return try catalogData(previous: previous)
  }
}

/// What the drawer of Lists shows first after a start.
public enum ListsStartDrawer: Sendable {
  case waiting
  /// The reader opened a book, or went to another page.
  case elsewhere
  case ready(ListsCatalog, books: ModelStringMap<ReadableItem>)
}

extension AppListsViewModel {
  public func catalogInputs(_ state: AppUiState) -> ListsCatalogInputs {
    ListsCatalogInputs(stored: lists, storedShelves: shelves, uiState: state)
  }

  func drawer(_ data: ListsCatalogData, _ ui: AppUiState) -> ListsCatalog {
    ListsCatalog(
      own: orderedForScreen(data.stored, data.stalled, data.finished.list), server: data.shelves,
      preferences: preferences, showing: choices.showing, progressByItemId: ui.progressByItemId,
      sourceOrder: ui.sourceOrder)
  }

  /// Read it until it answers. It waits for the saved books, the saved shelves and the lists worked out from them.
  public func startDrawer(_ ui: AppUiState) -> ListsStartDrawer {
    guard ui.activeReader == nil, ui.topLevel == .Library || ui.topLevel == .Lists else { return .elsewhere }
    guard shelves != nil, SourceType.allCases.allSatisfy(ui.hydratedSources.contains), let data = catalogData,
      data.isFor(catalogInputs(ui))
    else { return .waiting }
    return .ready(drawer(data, ui), books: data.itemsById)
  }

  /// Lists needs a synchronous first result. Other hosts read catalogData and can start empty.
  public func initialCatalog(_ inputs: ListsCatalogInputs) throws -> ListsCatalogData {
    if let catalogData { return catalogData }
    let data = try inputs.catalogData()
    catalogData = data
    return data
  }

  /// The calling screen keys and cancels this task by inputs, as produceState does.
  public func refreshCatalog(_ inputs: ListsCatalogInputs) async throws {
    guard catalogData?.isFor(inputs) != true else { return }
    let data = try await inputs.compute(previous: catalogData?.books)
    try Task.checkCancellation()
    if catalogData?.isFor(inputs) != true { catalogData = data }
  }

  // Read only inside the book-page callback so opening the library does not depend on a result.
  public func memberships(_ item: ReadableItem) -> [LibraryItemListMembership] {
    guard let data = catalogData else { return [] }
    return bookListMemberships(item.id, data.stored + data.shelves)
  }
}
