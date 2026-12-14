import AppCore
import CoreModel
import FeatureLists
import Foundation

private struct ListsScene: Codable {
  let route: ListsRouteState.Snapshot
  let index: Int
  let offset: Int
  let newList: Bool
  let smartSource: Bool
  let manual: UserListEditorState.Snapshot?
  let smart: SmartListEditorState.Snapshot?
}

extension ListHosts {
  var readerData: Data? { try? JSONEncoder().encode(reader.save()) }

  var sceneData: Data? {
    let grid = state.gridState
    let scene = ListsScene(
      route: state.save(), index: grid.firstVisibleItemIndex,
      offset: grid.firstVisibleItemScrollOffset,
      newList: state.isNewListOpen, smartSource: state.isSmartSourcePickOpen,
      manual: state.editDraft == nil ? nil : manual?.save(),
      smart: state.smartDraft == nil ? nil : smart?.save())
    return try? JSONEncoder().encode(scene)
  }

  func restoreScene(_ data: Data?, reader saved: Data?) {
    if let saved, let strings = try? JSONDecoder().decode([String].self, from: saved) {
      reader = AppReaderListContextSaver(restoring: strings)
    }
    guard let data, let value = try? JSONDecoder().decode(ListsScene.self, from: data) else {
      return
    }
    let previous = ListsRouteState.restore(value.route)
    state.isNewListOpen = value.newList
    state.isSmartSourcePickOpen = value.smartSource
    state.openListId = previous.openListId
    state.filter = previous.filter
    state.searchQuery = previous.searchQuery
    searching = graph.owner.uiState.topLevel == .Lists && !trimmed(previous.searchQuery).isEmpty
    state.gridState = .init(
      firstVisibleItemIndex: value.index, firstVisibleItemScrollOffset: value.offset)
    state.editDraft = value.manual.map(UserListEditorState.restoreDraft)
    state.smartDraft = try? value.smart.map(SmartListEditorState.restoreDraft)
  }
}
