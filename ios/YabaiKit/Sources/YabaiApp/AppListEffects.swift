import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import SwiftUI
import YabaiUI

/// Observe independent store publications even when AppUiState has not changed.
/// Never key the catalog worker on its own output or on the search text.
private struct ListChanges: Equatable {
  let inputs: ListsCatalogInputs
  let data: ObjectIdentifier?
  let preferences: ModelStringMap<ListPreference>
  let choices: ListsChoices
  let route: ListsRouteState.Snapshot
  let manual: UserListDraft?
  let smart: SmartListDraft?
  let books: ModelStringSet?
  let requests: [Bool]

  @MainActor init(_ model: AppListsViewModel, inputs: ListsCatalogInputs) {
    let state = model.routeState
    self.inputs = inputs
    data = model.catalogData.map(ObjectIdentifier.init)
    preferences = model.preferences
    choices = model.choices
    var saved = state.save()
    // The drawer answers the field by itself. Nothing below depends on its words.
    saved.searchQuery = nil
    route = saved
    manual = state.editDraft
    smart = state.smartDraft
    books = state.bookSelection
    requests = [
      state.isAddBooksRequested, state.isChangeFiltersRequested, state.isImportRequested,
      state.isRenameOpen, state.isDeleteOpen, state.isWhatListsShowsOpen, !trimmed(state.searchQuery).isEmpty,
    ]
  }
}

private struct SceneKey: Equatable {
  let route: ListsRouteState.Snapshot
  let manual: UserListDraft?
  let smart: SmartListDraft?
  let grid: ListsGridState
  let newList: Bool
  let smartSource: Bool
}

private struct HomeKey: Equatable {
  let lists: [UserList]
  let source: SourceType
  let items: [ReadableItem]
  let progress: ModelStringMap<ItemProgressSummary>
}

struct AppListEffects: ViewModifier {
  let frame: PhoneFrame
  @SceneStorage("reader_list") private var savedReader: Data?
  @SceneStorage("lists_scene") private var savedLists: Data?
  @SceneStorage("list_finished_dismissed") private var dismissed: String?
  @State private var restored = false

  func body(content: Content) -> some View {
    let graph = frame.graph
    let lists = frame.library.lists
    let model = graph.lists
    let ui = graph.owner.uiState
    let inputs = model.catalogInputs(ui)
    let changes = ListChanges(model, inputs: inputs)
    let shell = !ui.isReading && frame.start.resolved && frame.start.request == nil
    let catalog = shell && (ui.topLevel == .Library || ui.topLevel == .Lists) ? inputs : nil
    let home =
      shell && ui.topLevel == .Library
      ? HomeKey(
        lists: model.lists, source: ui.selectedSource, items: ui.items,
        progress: ui.progressByItemId) : nil
    let scene = SceneKey(
      route: model.routeState.save(), manual: changes.manual, smart: changes.smart,
      grid: lists.state.gridState, newList: lists.state.isNewListOpen,
      smartSource: lists.state.isSmartSourcePickOpen)
    let observed =
      content
      .onAppear {
        guard !restored else { return }
        restored = true
        lists.restoreScene(savedLists, reader: savedReader)
        if let id = ui.readerCompletionState?.itemId, dismissed.map(textKey) == textKey(id) {
          lists.finished = .init(model: model, dismissed: true)
        }
        lists.update()
        lists.updateReader(ui)
        savedReader = lists.readerData
      }
      .onLatest(of: ui) {
        lists.updateReader(ui)
        savedReader = lists.readerData
        lists.updateAdd()
        if ui.readerCompletionState == nil { dismissed = nil }
      }
      .onLatest(of: changes, initial: true) {
        lists.update()
        frame.search?.refreshLists()
        lists.updateAdd()
        lists.updateFinished(ui)
        lists.downloads.update(ui, onQueue: graph.owner.onKeepDownloaded)
      }
      .onLatest(of: model.finishedLists) { lists.updateFinished(ui) }
      .onLatest(of: lists.finished?.dismissed) {
        dismissed = lists.finished?.dismissed == true ? ui.readerCompletionState?.itemId : nil
      }
      .onLatest(of: model.routeState.libraryMode) { frame.library.update(graph.owner.uiState) }
    return
      observed
      .onLatest(of: scene) { savedLists = lists.sceneData }
      .onLatest(of: graph.tags.sortings) { lists.update() }
      .onLatest(of: shell) {
        if shell { lists.update() } else { lists.route.disappear() }
      }
      .task(latest: catalog) {
        guard let catalog else { return }
        do { try await model.refreshCatalog(catalog) } catch { frame.showFailure(error) }
      }
      .task(latest: home) {
        guard home != nil else { return }
        do { try await frame.library.refreshHomeOrder(ui) } catch { frame.showFailure(error) }
      }
      .onDisappear {
        lists.route.disappear()
        lists.downloads.stop()
      }
  }
}

extension LibraryRoute {
  func refreshHomeOrder(_ state: AppUiState) async throws {
    let card = try await graph.lists.homeReadingOrderCard(
      state,
      onListItemSelected: graph.owner.onListItemSelected,
      onOpenList: { [weak lists] in lists?.open($0) })
    try Task.checkCancellation()
    guard ui.selectedSource == state.selectedSource else { return }
    lists.readingOrder = card
    piles.update(ui, actions: itemActions(), read: graph.owner.onItemSelected)
  }
}
