import CoreCommon
import CoreModel
import FeatureLists
import FeatureLibrary

public func connectedListServers(_ uiState: AppUiState) -> ModelOrderedSet<SourceType> {
  ModelOrderedSet(SourceType.allCases.inRailOrder(uiState.sourceOrder).filter { source in
    let capabilities = source.profile.capabilities
    return (capabilities.contains(.READING_LISTS) || capabilities.contains(.SERVER_SHELVES))
      && uiState.connection(source).hasStoredSession
  })
}

public func smartListSources(_ uiState: AppUiState) -> [SourceType] {
  SourceType.allCases.inRailOrder(uiState.sourceOrder).filter {
    $0 != .LOCAL && uiState.connection($0).hasStoredSession
  } + [.LOCAL]
}

/// Retain while the Lists destination is mounted. The route itself survives in the lists owner.
@MainActor public final class ListsRoute {
  public let model: AppListsViewModel
  public let modes: AppListLibraryModes
  public let bar: ListsTopBar
  public var state: ListsRouteState { model.routeState }
  private let selectItem: ListItemSelection
  private let openSeries: @MainActor (ReadableItem) -> Void
  private let openBookPage: @MainActor (ReadableItem) -> Void
  private let scope: TaskScope
  private var stars: (data: ListsCatalogData, entries: [ItemJournalEntry],
                      ratings: ModelStringMap<LibraryRatingBadgeState>)?
  private var lastConnected: ModelOrderedSet<SourceType>?
  private var lastPage: [UInt16]?
  private var missing: [UInt16]?
  private var closeJob: Task<Void, Error>?
  private var kept: (key: CatalogKey, catalog: ListsCatalog)?
  private struct CatalogKey: Equatable {
    let books: ListsCatalogData
    let preferences: ModelStringMap<ListPreference>
    let showing: ListsShowing
    let progress: CatalogListIdentity
    let order: [SourceType]

    static func == (a: Self, b: Self) -> Bool {
      a.books === b.books && a.preferences == b.preferences && a.showing == b.showing
        && a.progress === b.progress && a.order == b.order
    }
  }

  public init(
    model: AppListsViewModel, app: any ListLibraryActions, scope: TaskScope,
    toast: @escaping ListsToast, onListItemSelected: @escaping ListItemSelection,
    onOpenSeries: @escaping @MainActor (ReadableItem) -> Void = { _ in },
    onOpenBookPage: @escaping @MainActor (ReadableItem) -> Void = { _ in }
  ) {
    self.model = model
    self.scope = scope
    modes = AppListLibraryModes(app: app, model: model, onFailure: shelfFailureToast(toast))
    bar = ListsTopBar(model: model, toast: toast)
    selectItem = onListItemSelected
    openSeries = onOpenSeries
    openBookPage = onOpenBookPage
  }

  public func disappear() {
    closeJob?.cancel()
    missing = nil
    lastPage = nil
    lastConnected = nil
  }

  /// Call after a change to the route, observed stores, cached books or application state.
  public func update(requestImport: () -> Void) throws -> ListsPresentation {
    let ui = modes.app.uiState
    let inputs = model.catalogInputs(ui)
    let data = try model.initialCatalog(inputs)
    model.useCatalog(data.lookup)
    if lastConnected != inputs.connected {
      lastConnected = inputs.connected
      if !inputs.connected.isEmpty { model.refreshShelves() }
    }
    let key = CatalogKey(books: data, preferences: model.preferences, showing: model.choices.showing,
                         progress: ui.progressIdentity, order: ui.sourceOrder)
    let catalog: ListsCatalog
    if let kept, kept.key == key {
      catalog = kept.catalog
    } else {
      catalog = ListsCatalog(
        own: orderedForScreen(data.stored, data.stalled, data.finished.list), server: data.shelves,
        preferences: key.preferences, showing: key.showing, progressByItemId: ui.progressByItemId,
        sourceOrder: ui.sourceOrder)
      kept = (key, catalog)
    }
    let open = state.openListId.flatMap { id in
      // A computed list can become empty while its page is open.
      data.stored.first { textEquals($0.id, id) }
        ?? (textEquals(data.stalled.id, id) ? data.stalled : nil)
        ?? (textEquals(data.finished.list.id, id) ? data.finished.list : nil)
        ?? data.shelves.first { textEquals($0.id, id) }
    }
    reconcilePage(open, loaded: !model.lists.isEmpty && model.shelves != nil)
    state.updateSelectableIds(from: catalog)
    if state.openListSnapshot != open { state.openListSnapshot = open }
    if let open {
      if state.isAddBooksRequested { state.isAddBooksRequested = false; modes.addBooks(open) }
      if state.isChangeFiltersRequested { state.isChangeFiltersRequested = false; modes.editList(open) }
    }
    if state.isImportRequested { state.isImportRequested = false; requestImport() }
    if open?.kind != .Finished {
      stars = nil
    } else if stars?.data !== data || stars?.entries != ui.journalSnapshot.entries {
      stars = (data, ui.journalSnapshot.entries, data.finished.ratings(ui.journalRatingByItemId()))
    }
    return ListsPresentation(
      catalog: catalog, data: data, openList: open, state: state, ui: ui, model: model,
      connected: inputs.connected, ratings: stars?.ratings ?? [:])
  }

  private func reconcilePage(_ open: UserList?, loaded: Bool) {
    let absent = loaded && open == nil ? state.openListId.map(textKey) : nil
    if absent != missing {
      closeJob?.cancel()
      missing = absent
      if let absent {
        closeJob = scope.launch { @MainActor [state] in
          try await Task.sleep(for: .milliseconds(500))
          try Task.checkCancellation()
          if state.openListId.map(textKey) == absent && state.openListSnapshot == nil { state.back() }
        }
      }
    }
    let page = open.map { textKey($0.id) }
    if lastPage != page {
      lastPage = page
      if let open {
        if open.server != nil { model.refreshList(open) }
        model.markPageOpened(open.id)
      }
    }
  }

  public func openBook(_ list: UserList, _ book: UserListBook) {
    guard let item = book.item else { return }
    if item.sourceType.profile.capabilities.contains(.SERVER_COLLECTIONS) && item.isSeriesContainer() {
      openSeries(item)
    } else {
      model.openBookFromList(list, item: item, onListItemSelected: selectItem)
    }
  }

  public var actions: ListsScreenActions {
    ListsScreenActions(
      onFilterChange: { [state] in state.filter = $0 },
      onPlaceChoiceChange: { [model] in model.setPlaceChoice($0, $1) },
      onOpenList: { [state] in state.openList($0.id) },
      onContinue: { [self] in openBook($0.list, $0.next) },
      onOpenBook: { [self] in openBookPage($0) },
      onPin: { [state, model, bar] lists, pin in
        if state.selection != nil && pin { bar.pinSelection() }
        else { model.setPinned(lists.map(\.id), pinned: pin) }
      },
      onHide: { [state, model, bar] lists, hide in
        if state.selection != nil && hide { bar.hideSelection() }
        else { model.setHidden(lists.map(\.id), hidden: hide) }
      },
      onEdit: { [modes] in modes.editList($0) },
      onSelectionChange: { [state] in state.selection = $0 },
      onShowWhatListsShows: { [state] in state.isWhatListsShowsOpen = true })
  }

  public func showAgain(_ list: UserList) { model.setHidden([list.id], hidden: false) }

  public func create(_ name: String, _ server: NewListServer?) {
    if let server {
      guard let request = state.beginSave() else { return }
      model.createServerList(
        server.sourceType, name: name, items: [],
        onCreated: { [state] in state.finishSave(request, succeeded: true, createdId: $0) },
        onFailure: { [state, report = modes.onFailure] in
          state.finishSave(request, succeeded: false)
          report($0)
        })
    } else {
      state.isNewListOpen = false
      model.createList(name, items: []) { [state] in state.openList($0) }
    }
  }

  public func rename(_ list: UserList, name: String, description: String) {
    guard !trimmed(name).isEmpty else { return }
    state.isRenameOpen = false
    model.renameList(list, name: trimmed(name), description: trimmed(description), onFailure: modes.onFailure)
  }

  public func delete(_ list: UserList) {
    state.isDeleteOpen = false
    model.deleteList(list, onFailure: modes.onFailure)
    state.back()
  }

  public func deleteFromEditor() {
    let list = state.openListSnapshot
    if state.smartDraft != nil {
      state.smartDraft = nil
      if let list { delete(list) }
    } else if let list {
      model.deleteList(list, onFailure: modes.onFailure)
      state.editDraft = nil
      state.back()
    }
  }
}
