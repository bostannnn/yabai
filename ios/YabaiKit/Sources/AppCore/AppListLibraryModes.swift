import CoreModel
import FeatureLibrary
import FeatureLists

/// The navigation and filters owned by the application, supplied by line 38.
@MainActor public protocol ListLibraryActions: AnyObject {
  var uiState: AppUiState { get }
  func onLibraryFiltersChanged(_ filters: LibraryFilterState, source: SourceType, persist: Bool)
  func openLibrarySource(_ source: SourceType)
  func onTopLevelSelected(_ destination: TopLevelDestination)
}

public func addBooksSource(_ list: UserList, _ uiState: AppUiState) -> SourceType {
  list.server?.sourceType ?? uiState.selectedSource
}

@MainActor public final class AppListLibraryModes {
  let app: any ListLibraryActions
  let model: AppListsViewModel
  let state: ListsRouteState
  let onFailure: ListCallback

  public init(
    app: any ListLibraryActions, model: AppListsViewModel, onFailure: @escaping ListCallback
  ) {
    self.app = app
    self.model = model
    state = model.routeState
    self.onFailure = onFailure
  }

  public func startListLibraryMode(_ mode: ListLibraryMode, filters: LibraryFilterState?) {
    state.libraryMode = mode
    if let filters { app.onLibraryFiltersChanged(filters, source: mode.sourceType, persist: false) }
    app.openLibrarySource(mode.sourceType)
  }

  public func endListLibraryMode(openListId: String?) {
    guard let mode = state.libraryMode else { return }
    state.libraryMode = nil
    switch mode {
    case .NewSmart(let source, let previous), .ChangeFilters(_, _, let source, let previous):
      app.onLibraryFiltersChanged(previous, source: source, persist: true)
    case .AddBooks: break
    }
    if let id = openListId {
      state.openList(id)
      app.onTopLevelSelected(.Lists)
    }
  }

  public func pickSmartSource(_ source: SourceType) {
    state.isSmartSourcePickOpen = false
    startListLibraryMode(
      .NewSmart(sourceType: source, previousFilters: app.uiState.ownLibraryFilters(source)),
      filters: .init())
  }

  public func editList(_ list: UserList) {
    if list.changesInFilters, let picks = list.smart?.filter {
      startListLibraryMode(
        .ChangeFilters(listId: list.id, listName: list.name, sourceType: picks.sourceType,
                       previousFilters: app.uiState.ownLibraryFilters(picks.sourceType)),
        filters: picks.filters)
    } else {
      state.openList(list.id)
      if list.smart != nil { state.smartDraft = list.toSmartDraft() }
      else { state.editDraft = list.toDraft() }
    }
  }

  public func addBooks(_ list: UserList) {
    startListLibraryMode(
      .AddBooks(listId: list.id, listName: list.name, sourceType: addBooksSource(list, app.uiState),
                inList: ModelStringSet(list.entries.map(\.itemId)), everySource: list.server == nil), filters: nil)
  }

  private func listFor(_ id: String) -> UserList? {
    if let snapshot = state.openListSnapshot, textEquals(snapshot.id, id) { return snapshot }
    return model.lists.first { textEquals($0.id, id) }
  }

  public func listFilterMode(onSaveAsList: @escaping (LibraryFilterState) -> Void) -> LibraryFilterListMode? {
    let ui = app.uiState
    guard !ui.isSeriesBrowseActive else { return nil }
    let filters = ui.selectedLibraryFilters
    switch state.libraryMode {
    case .NewSmart:
      return LibraryFilterListMode(
        title: "New smart list", primaryLabel: "Save as list", primaryEnabled: !filters.isEmpty,
        onPrimary: { onSaveAsList(filters) },
        onCancel: { [self] in
          endListLibraryMode(openListId: nil)
          app.onTopLevelSelected(.Lists)
        })
    case .ChangeFilters(let id, let name, _, _):
      let save: (String) -> Void = { [self] value in
        let title = trimmed(value)
        guard !title.isEmpty, !filters.isEmpty, var draft = listFor(id)?.toSmartDraft() else { return }
        let spec = smartSpecFromFilters(filters, ui)
        draft.name = title
        draft.rules = spec.rules
        draft.filter = spec.filter
        model.saveSmartDraft(draft, onFailure: onFailure)
        endListLibraryMode(openListId: id)
      }
      return LibraryFilterListMode(
        title: name, primaryLabel: "Save changes", cancelLabel: "Discard",
        primaryEnabled: !filters.isEmpty, countBefore: listFor(id)?.entries.count,
        onSaveNamed: save, onPrimary: { save(name) },
        onCancel: { [self] in endListLibraryMode(openListId: id) })
    default: return nil
    }
  }

  public func finishAddingBooks(picked: [ReadableItem], shown: [ReadableItem], returnToList: Bool = true) throws {
    guard case .AddBooks(let id, _, _, let inList, _) = state.libraryMode else { return }
    if let list = listFor(id) {
      let change = try addingChange(picked: picked, shown: shown, inList: inList, catalog: app.uiState.items)
      if !change.added.isEmpty { model.setInList(list, items: change.added, inList: true, onFailure: onFailure) }
      if !change.removed.isEmpty { model.setInList(list, items: change.removed, inList: false, onFailure: onFailure) }
    }
    endListLibraryMode(openListId: returnToList ? id : nil)
  }
}

extension AppListsViewModel {
  public func renameList(_ list: UserList, name: String, description: String, onFailure: @escaping ListCallback) {
    if var smart = list.toSmartDraft() {
      smart.name = name
      saveSmartDraft(smart, onFailure: onFailure)
    } else {
      var draft = list.toDraft()
      draft.name = name
      draft.description = description
      applyDraft(draft, onFailure: onFailure)
    }
  }

  public func changeListBooks(
    _ list: UserList, picked: ModelStringSet, remove: Bool, catalog: [ReadableItem],
    onFailure: @escaping ListCallback
  ) -> @MainActor @Sendable () -> Void {
    let before = list.toDraft()
    applyDraft(list.changingBooks(picked, remove: remove), onFailure: onFailure)
    return { [self] in
      let readded = remove ? catalog.filter { picked.contains($0.id) } : []
      restoreDraft(list, before: before, readded: readded, onFailure: onFailure)
    }
  }
}
