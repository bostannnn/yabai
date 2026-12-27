import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import SwiftUI
import YabaiUI

/// The scaffold may see the request before navigation lands. Only leaving
/// the requested library after arrival counts as abandoning the mode.
@MainActor @Observable final class ListAddingSession {
  private var mode: ListLibraryMode?
  private var entered = false
  private var pickedIds = ModelStringSet()
  private var edits = ModelStringMap<ReadableItem>()

  private(set) var askingToSave = false
  var isAdding: Bool { if case .AddBooks = mode { return entered }; return false }
  func contains(_ id: String) -> Bool { pickedIds.contains(id) }
  var count: Int { pickedIds.count }
  var question: String {
    guard case .AddBooks(_, let name, _, _, _) = mode else { return "" }
    return "Save changes to \(name)?"
  }
  var summary: String {
    let added = changes.picked.count
    let removed = edits.count - added
    func books(_ n: Int) -> String { n == 1 ? "1 book" : "\(n) books" }
    if removed == 0 { return "\(books(added)) added" }
    if added == 0 { return "\(books(removed)) removed" }
    return "\(books(added)) added, \(removed) removed"
  }

  func reset() {
    askingToSave = false
    mode = nil
    entered = false
    pickedIds = []
    edits = [:]
  }

  func reconcile(_ lists: ListHosts, ui: AppUiState, screen: LibraryScreenState?) {
    let next = lists.state.libraryMode
    if mode != next {
      if case .AddBooks = mode { screen?.closeSelection() }
      if mode != nil { screen?.dismissFilters() }
      reset()
      mode = next
      if case .AddBooks(_, _, _, let included, _) = next { pickedIds = included }
    }
    guard let mode else { return }
    if ui.topLevel == .Library && mode.accepts(ui.selectedSource) {
      entered = true
    } else if entered {
      if !edits.isEmpty {
        askingToSave = true
        if screen?.input.addingToList != nil { screen?.closeSelection() }
        return
      }
      lists.route.modes.endListLibraryMode(openListId: nil)
      reconcile(lists, ui: ui, screen: screen)
    }
  }

  func resolve(_ lists: ListHosts, save: Bool) {
    guard askingToSave, case .AddBooks = mode else { return }
    do {
      if save {
        let delta = changes
        try lists.route.modes.finishAddingBooks(picked: delta.picked, shown: delta.shown, returnToList: false)
      } else {
        lists.route.modes.endListLibraryMode(openListId: nil)
      }
      reset()
    } catch { lists.showError(error) }
  }

  func toggleSearchResult(_ item: ReadableItem) -> Bool {
    guard entered, case .AddBooks = mode else { return false }
    edit(item, picked: !pickedIds.contains(item.id))
    return true
  }

  // A browse context can disappear, return, or load its books in multiple passes.
  // Only record actual changes to the original membership, across all those views.
  func edit(_ item: ReadableItem, picked: Bool) {
    guard entered, let mode, case .AddBooks(_, _, _, let included, _) = mode,
      mode.accepts(item.sourceType), picked != pickedIds.contains(item.id)
    else { return }
    if picked { pickedIds.insert(item.id) } else { pickedIds.remove(item.id) }
    edits[item.id] = picked == included.contains(item.id) ? nil : item
  }

  var changes: (picked: [ReadableItem], shown: [ReadableItem]) {
    // The ordered map keeps the pick order even when the last screen is sorted differently.
    let changed = edits.values
    return (changed.filter { pickedIds.contains($0.id) }, changed)
  }

  func seed(_ screen: LibraryScreenState, tip: LibrarySelectionTip) {
    guard entered, let mode, case .AddBooks = mode,
      mode.accepts(screen.input.source), screen.input.selectAnyItem
    else { return }
    let available = ModelStringSet(screen.allSelectableItems.map(\.id))
    let picks = pickedIds.filter(available.contains)
    guard !screen.selectionMode || !picks.elementsEqual(screen.selectedIds, by: textEquals) else {
      return
    }
    if !screen.selectionMode { tip.markSelected() }
    screen.restoreSelection(picks)
  }
}

extension LibraryRoute {
  func listInput(_ input: inout LibraryScreenInput) {
    guard let mode = lists.state.libraryMode, ui.topLevel == .Library,
      mode.accepts(ui.selectedSource)
    else { return }
    if case .AddBooks(_, let name, _, _, _) = mode {
      input.selectAnyItem = true
      input.addingToList = name
    } else if !ui.isSeriesBrowseActive {
      input.filterPanelRequest = 1
      input.filterListMode = lists.route.modes.listFilterMode { [weak lists] in lists?.askToSave($0)
      }
    }
  }

  func cancelAdding(_ screen: LibraryScreenState) {
    if case .AddBooks(let id, _, _, _, _) = lists.state.libraryMode {
      lists.route.modes.endListLibraryMode(openListId: id)
      lists.adding.reset()
    }
    screen.closeSelection()
  }

  func doneAddingBooks(_ screen: LibraryScreenState) {
    let changes = lists.adding.changes
    do {
      try lists.route.modes.finishAddingBooks(picked: changes.picked, shown: changes.shown)
      lists.adding.reset()
      screen.closeSelection()
    } catch { lists.showError(error) }
  }

  func applyFilters(_ filters: LibraryFilterState, ofLibrary source: SourceType? = nil) {
    let owner = graph.owner
    let current = owner.uiState
    let persist = lists.state.libraryMode == nil
    if let source {
      pileReturn.picked(source: source, before: current.ownLibraryFilters(source), now: filters)
      owner.onLibraryFiltersChanged(filters, source: source, persist: persist)
    } else {
      if !current.isSeriesBrowseActive {
        pileReturn.picked(source: current.selectedSource, before: current.selectedLibraryFilters, now: filters)
      }
      owner.onLibraryFiltersChanged(filters, persist: persist)
    }
  }
}

struct AddingBooksBar: View {
  let route: LibraryRoute
  let screen: LibraryScreenState
  @Environment(\.appTheme) private var theme
  var body: some View {
    HStack(spacing: AppLayout.smallGap) {
      Text("\(route.lists.adding.count) picked").appTextStyle(
        DesignTokens.Typography.sectionHeading)
      Spacer(minLength: AppLayout.smallGap)
      AppButton("Done") { route.doneAddingBooks(screen) }.minimumTouchTarget()
    }
    .padding(AppLayout.gutter)
    .background(theme.colors[.surfaceSelected].color)
  }
}
