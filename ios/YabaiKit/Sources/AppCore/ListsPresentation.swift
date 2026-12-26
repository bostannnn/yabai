import CoreModel
import FeatureLibrary
import FeatureLists

/// Inputs for the existing screen owners. Keep the owners across updates to retain scroll and edits.
@MainActor public struct ListsPresentation {
  public enum Content {
    case smart(SmartListDraft), manual(UserListDraft, UserList), page(UserList), lists
  }
  package let ratings: ModelStringMap<LibraryRatingBadgeState>
  public let content: Content
  public let catalog: ListsCatalog
  public let data: ListsCatalogData
  public let underWay: UserListUnderWay?
  public let sources: [SourceType]
  public let newServers: [NewListServer]
  public let magicServers: [SourceType]
  public let shelfNames: [String]
  public let libraryTitlesById: ModelStringMap<String>
  private let state: ListsRouteState
  private let ui: AppUiState

  init(
    catalog: ListsCatalog, data: ListsCatalogData, openList: UserList?, state: ListsRouteState,
    ui: AppUiState, model: AppListsViewModel, connected: ModelOrderedSet<SourceType>,
    ratings: ModelStringMap<LibraryRatingBadgeState> = [:]
  ) {
    self.ratings = ratings
    self.state = state
    self.ui = ui
    self.catalog = catalog
    self.data = data
    sources = smartListSources(ui)
    newServers = newListServers(connected, ui.sourceOrder)
    magicServers = magicShelfServers(connected, sourceOrder: ui.sourceOrder, keepsRuledLists: model.keepsRuledLists)
    shelfNames = smartShelfNames(model.shelves ?? [], connected: connected)
    libraryTitlesById = ModelStringMap(ui.libraries.map { ($0.id, $0.title) })
    if let draft = state.smartDraft { content = .smart(draft) }
    else if let list = openList, let draft = state.editDraft, textEquals(list.id, draft.listId) {
      content = .manual(draft, list)
    } else if let list = openList { content = .page(list) }
    else { content = .lists }
    if case .lists = content, trimmed(state.searchQuery).isEmpty, state.filter == .All {
      underWay = readingOrderUnderWay(model.lists, data.itemsById, ui.progressByItemId)
    } else { underWay = nil }
  }

  public func smartEditor(
    _ draft: SmartListDraft, tagKindOf: @escaping (String) -> LibraryTagKind = { _ in .THEME }
  ) throws -> SmartListEditorState {
    try SmartListEditorState(
      draft: draft, items: ui.items, progressByItemId: ui.progressByItemId, onDevice: ui.locallyAvailableRemoteItemIds,
      servers: magicServers, canDelete: !draft.isNew, shelfNames: shelfNames, tagKindOf: tagKindOf,
      onDraftChange: { [state] in state.smartDraft = $0 })
  }

  public func manualEditor(_ draft: UserListDraft, list: UserList) -> UserListEditorState {
    UserListEditorState(
      draft: draft, entriesById: ModelStringMap(list.entries.map { ($0.itemId, $0) }),
      itemsById: data.itemsById, canDelete: list.canDeleteInEditor, orders: list.orders,
      serverName: list.server?.sourceType.displayName(), canReorder: list.canMoveBooks,
      showsBooks: list.kind != .Smart, onDraftChange: { [state] in state.editDraft = $0 })
  }

  // Within an immutable catalog, a list id fixes both membership and order.
  package struct PageBooksKey: Equatable {
    let listId: [UInt16]
    let data: ListsCatalogData
    let progress: CatalogListIdentity

    package static func == (lhs: Self, rhs: Self) -> Bool {
      lhs.data === rhs.data && lhs.progress === rhs.progress && lhs.listId == rhs.listId
    }
  }

  package func pageBooksKey(_ list: UserList) -> PageBooksKey {
    PageBooksKey(listId: textKey(list.id), data: data, progress: ui.progressIdentity)
  }

  public func downloadLine(_ list: UserList) throws -> String? {
    try list.downloadLine(itemsById: data.itemsById, progress: ui.progressByItemId,
                          onDevice: ui.locallyAvailableRemoteItemIds)
  }

  public func page(
    _ list: UserList, route: ListsRoute, onFilters: @escaping (UserListPageState) -> Void
  ) throws -> UserListPageState {
    let page = try UserListPageState(
      list: list, books: list.books(data.itemsById, ui.progressByItemId),
      onDeviceItemIds: ui.locallyAvailableRemoteItemIds, ratingByItemId: ratings,
      canSelect: true, allowsBookChanges: { $0.takesBooksByHand },
      onOpenBook: { [state] in route.openBook(state.openListSnapshot ?? list, $0) },
      onEdit: { [state] in route.modes.editList(state.openListSnapshot ?? list) },
      onAddBooks: { [state] in
        let current = state.openListSnapshot ?? list
        if current.takesBooksByHand { route.modes.addBooks(current) }
      },
      onFilters: onFilters, onSelectionChange: { [state] selection in
        if selection == nil || (state.openListSnapshot ?? list).takesBooksByHand {
          state.bookSelection = selection
        }
      })
    route.bar.synchronize(page)
    return page
  }
}
