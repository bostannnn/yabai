import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import SwiftUI
import YabaiUI

/// The scaffold may see the request before navigation lands. Only leaving
/// the requested library after arrival counts as abandoning the mode.
@MainActor final class ListAddingSession {
  private var mode: ListLibraryMode?
  private var entered = false
  private var pickedIds = ModelStringSet()
  private var edits = ModelStringMap<ReadableItem>()

  func reset() {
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
      if case .AddBooks(_, _, _, let included) = next { pickedIds = included }
    }
    guard let mode else { return }
    if ui.topLevel == .Library && ui.selectedSource == mode.sourceType {
      entered = true
    } else if entered {
      lists.route.modes.endListLibraryMode(openListId: nil)
      reconcile(lists, ui: ui, screen: screen)
    }
  }

  // A browse context can disappear, return, or load its books in multiple passes.
  // Only record actual changes to the original membership, across all those views.
  func edit(_ item: ReadableItem, picked: Bool) {
    guard entered, case .AddBooks(_, _, let source, let included) = mode,
      item.sourceType == source, picked != pickedIds.contains(item.id)
    else { return }
    if picked { pickedIds.insert(item.id) } else { pickedIds.remove(item.id) }
    edits[item.id] = picked == included.contains(item.id) ? nil : item
  }

  func changes(in screen: LibraryScreenState) -> (picked: [ReadableItem], shown: [ReadableItem]) {
    guard !edits.isEmpty else { return ([], []) }
    // Keep the grid order for visible edits. Retain the user's other edits across filters.
    let visible = screen.allSelectableItems.filter { edits[$0.id] != nil }
    let visibleIds = ModelStringSet(visible.map(\.id))
    let changed = visible + edits.values.filter { !visibleIds.contains($0.id) }
    return (changed.filter { pickedIds.contains($0.id) }, changed)
  }

  func seed(_ screen: LibraryScreenState, tip: LibrarySelectionTip) {
    guard entered, case .AddBooks(_, _, let source, _) = mode,
      screen.input.source == source, screen.input.selectAnyItem
    else { return }
    let available = ModelStringSet(screen.allSelectableItems.map(\.id))
    guard !available.isEmpty else { return }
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
      ui.selectedSource == mode.sourceType
    else { return }
    if case .AddBooks(_, let name, _, _) = mode {
      input.selectAnyItem = true
      input.addingToList = name
    } else {
      input.filterPanelRequest = 1
      input.filterListMode = lists.route.modes.listFilterMode { [weak lists] in lists?.askToSave($0)
      }
    }
  }

  func cancelAdding(_ screen: LibraryScreenState) {
    if case .AddBooks(let id, _, _, _) = lists.state.libraryMode {
      lists.route.modes.endListLibraryMode(openListId: id)
      lists.adding.reset()
    }
    screen.closeSelection()
  }

  func doneAddingBooks(_ screen: LibraryScreenState) {
    let changes = lists.adding.changes(in: screen)
    do {
      try lists.route.modes.finishAddingBooks(picked: changes.picked, shown: changes.shown)
      lists.adding.reset()
      screen.closeSelection()
    } catch { lists.showError(error) }
  }

  func applyFilters(_ filters: LibraryFilterState) {
    graph.owner.onLibraryFiltersChanged(filters, persist: lists.state.libraryMode == nil)
  }
}

struct AddingBooksBar: View {
  let route: LibraryRoute
  let screen: LibraryScreenState
  @Environment(\.appTheme) private var theme
  var body: some View {
    HStack(spacing: AppLayout.smallGap) {
      Text("\(screen.selectedIds.count) picked").appTextStyle(
        DesignTokens.Typography.sectionHeading)
      Spacer(minLength: AppLayout.smallGap)
      AppButton("Done") { route.doneAddingBooks(screen) }
    }
    .padding(AppLayout.gutter)
    .background(theme.colors[.surfaceSelected].color)
  }
}
