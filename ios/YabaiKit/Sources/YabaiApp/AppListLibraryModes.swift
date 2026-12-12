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
  private var seeded = ModelStringSet()

  func reconcile(_ lists: ListHosts, ui: AppUiState, screen: LibraryScreenState?) {
    let next = lists.state.libraryMode
    if mode != next {
      if case .AddBooks = mode { screen?.closeSelection() }
      if mode != nil { screen?.dismissFilters() }
      mode = next
      entered = false
      seeded = []
    }
    guard let mode else { return }
    if ui.topLevel == .Library && ui.selectedSource == mode.sourceType {
      entered = true
    } else if entered {
      lists.route.modes.endListLibraryMode(openListId: nil)
      reconcile(lists, ui: ui, screen: screen)
    }
  }

  func seed(_ screen: LibraryScreenState, tip: LibrarySelectionTip) {
    guard entered, case .AddBooks(_, _, let source, let included) = mode,
      screen.input.source == source, screen.input.selectAnyItem
    else { return }
    let available = ModelStringSet(screen.allSelectableItems.map(\.id))
    guard !available.isEmpty else { return }
    var selected = ModelStringSet(screen.selectedIds)
    if seeded.insert(screen.input.browseContextKey) {
      for id in included where available.contains(id) { selected.insert(id) }
    }
    let picks = selected.filter(available.contains)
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
    }
    screen.closeSelection()
  }

  func doneAddingBooks(_ screen: LibraryScreenState) {
    let shown = screen.allSelectableItems
    let ids = ModelStringSet(screen.selectedIds)
    do {
      try lists.route.modes.finishAddingBooks(
        picked: shown.filter { ids.contains($0.id) }, shown: shown)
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
