import CoreModel
import FeatureLists
import YabaiUI

@MainActor public final class ListsTopBar {
  private let model: AppListsViewModel
  private let state: ListsRouteState
  private let toast: ListsToast
  init(model: AppListsViewModel, toast: @escaping ListsToast) {
    self.model = model
    state = model.routeState
    self.toast = toast
  }

  public enum Mode {
    case lists, selectingLists, page, selectingBooks
    case editor(title: String, primary: String, enabled: Bool)
  }

  public var mode: Mode {
    if state.selection != nil && state.openListId == nil { return .selectingLists }
    if let draft = state.smartDraft {
      let title = draft.isNew ? "New smart list" : draft.onServer != nil ? "Edit magic shelf" : "Edit smart list"
      return .editor(title: title, primary: draft.isNew ? "Create" : "Done", enabled: draft.canSave && !state.saving)
    }
    if let draft = state.editDraft {
      let title = switch draft.kind {
      case .ServerShelf: "Edit shelf"
      case .ServerCollection: "Edit collection"
      case .ServerReadingList: "Edit reading list"
      default: "Edit list"
      }
      return .editor(title: title, primary: "Done", enabled: !trimmed(draft.name).isEmpty && !state.saving)
    }
    if state.openListId != nil { return state.bookSelection == nil ? .page : .selectingBooks }
    return .lists
  }

  public func newList() { state.isNewListOpen = true }
  public func newSmart() { state.isSmartSourcePickOpen = true }
  public func requestImport() { state.isImportRequested = true }
  public func whatShows() { state.isWhatListsShowsOpen = true }
  public func selectSeveral() { state.selection = [] }
  public var selectionTitle: String? {
    if let selection = state.selection, state.openListId == nil {
      return selection.isEmpty ? "Select lists" : "\(selection.count) selected"
    }
    return state.bookSelection.map { "\($0.count) selected" }
  }
  public func cancelEditing() {
    if state.smartDraft != nil { state.smartDraft = nil } else { state.editDraft = nil }
  }
  public func save() {
    guard case .editor(_, _, true) = mode, let request = state.beginSave() else { return }
    let report = shelfFailureToast(toast)
    let failure: ListCallback = { [state] message in
      state.finishSave(request, succeeded: false)
      report(message)
    }
    let saved: ListCallback = { [state] _ in state.finishSave(request, succeeded: true) }
    if let draft = state.smartDraft {
      model.saveSmartDraft(
        draft, onCreated: { [state] in state.finishSave(request, succeeded: true, createdId: $0) },
        onServerSaved: saved, onFailure: failure)
      if draft.onServer == nil && !draft.isNew { state.finishSave(request, succeeded: true) }
    } else if let draft = state.editDraft {
      model.applyDraft(draft, onServerSaved: saved, onFailure: failure)
      if !draft.isOnServer { state.finishSave(request, succeeded: true) }
    }
  }

  public func menu() -> [AppContextAction] {
    guard let id = state.openListId else { return [] }
    let list = state.openListSnapshot.flatMap { textEquals($0.id, id) ? $0 : nil }
    return listPageMenu(
      list: list, preference: model.preferences[id] ?? .init(),
      onEdit: { [state] in state.isChangeFiltersRequested = true },
      onAddBooks: list?.takesBooksByHand == true ? { [state] in state.isAddBooksRequested = true } : nil,
      onSelect: { [state] in state.bookSelection = [] },
      onRename: { [state] in state.isRenameOpen = true },
      onPin: { [model] in model.setPinned([id], pinned: $0) },
      onHide: { [model] in model.setHidden([id], hidden: $0) },
      onDelete: { [state] in state.isDeleteOpen = true })
  }

  /// Consume the route's dialog requests once. The existing page owns fields and dismissal.
  public func synchronize(_ page: UserListPageState) {
    guard state.openListId.map(textKey) == textKey(page.list.id) else { return }
    if page.selection != state.bookSelection { page.selection = state.bookSelection }
    if state.isRenameOpen {
      state.isRenameOpen = false
      page.startRename()
    }
    if state.isDeleteOpen {
      state.isDeleteOpen = false
      page.deleteOpen = true
    }
  }

  public func pinSelection() {
    guard let selected = state.selection, !selected.isEmpty else { return }
    let ids = selected.filter { model.preferences[$0]?.isPinned != true }
    state.selection = nil
    model.setPinned(ids, pinned: true)
    toast(AppToastMessage(text: ids.count == 1 ? "1 list pinned" : "\(ids.count) lists pinned",
                          actionLabel: "Undo", onAction: { [model] in model.setPinned(ids, pinned: false) }))
  }

  public func hideSelection() {
    guard let selected = state.selection, !selected.isEmpty else { return }
    let ids = Array(selected)
    state.selection = nil
    model.setHidden(ids, hidden: true)
    toast(AppToastMessage(text: ids.count == 1 ? "1 list hidden" : "\(ids.count) lists hidden",
                          actionLabel: "Undo", onAction: { [model] in model.setHidden(ids, hidden: false) }))
  }

  public var canSelectAllBooks: Bool {
    guard let list = state.openListSnapshot, let selected = state.bookSelection else { return false }
    return selected.count < list.entries.count
  }

  public func changeBooks(_ picked: ModelStringSet, remove: Bool, catalog: [ReadableItem]) {
    guard let list = state.openListSnapshot, !picked.isEmpty, remove || list.canMoveBooks else { return }
    let undo = model.changeListBooks(list, picked: picked, remove: remove, catalog: catalog,
                                     onFailure: shelfFailureToast(toast))
    state.bookSelection = nil
    let count = picked.count == 1 ? "1 book" : "\(picked.count) books"
    toast(AppToastMessage(text: remove ? "\(count) removed" : "\(count) moved to the top",
                          icon: remove ? .removed : .done, actionLabel: "Undo", onAction: undo))
  }
}
