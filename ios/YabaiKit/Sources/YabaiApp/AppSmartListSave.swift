import AppCore
import CoreModel
import FeatureLists
import SwiftUI
import YabaiUI

struct SavePresentation {
  let choice: SaveFiltersChoice
  let inFilters: Bool
}

extension ListHosts {
  func askToSave(_ filters: LibraryFilterState) {
    guard !filters.isEmpty else { return }
    let choice = graph.lists.saveFiltersChoice(filters, graph.owner.uiState)
    if case .NewSmart = state.libraryMode {
      save = SavePresentation(choice: choice, inFilters: true)
    } else {
      save = SavePresentation(choice: choice, inFilters: false)
    }
  }

  func createSmart(_ name: String, _ server: NewListServer?) {
    guard let request = save else { return }
    var created: ListCallback?
    if request.inFilters {
      created = { [modes = route.modes] in modes.endListLibraryMode(openListId: $0) }
    }
    graph.lists.saveFiltersAsList(
      request.choice, name: name, server: server,
      onDismiss: { save = nil }, onOpenList: { [weak self] in self?.open($0) },
      onCreated: created, toast: graph.toasts.show)
  }
}

struct SaveFiltersDialog: View {
  let lists: ListHosts
  let inFilters: Bool
  var body: some View {
    EmptyPresenter().appDialog(
      isPresented: Binding(
        get: { lists.save?.inFilters == inFilters },
        set: { if !$0 && lists.save?.inFilters == inFilters { lists.save = nil } })
    ) {
      if let request = lists.save {
        ListNameDialog(
          servers: request.choice.servers,
          subtitle: "It keeps these filters, so it changes as your library does.",
          title: "Save as list",
          deviceLine: "Books from this library; Change filters can change it later.",
          create: lists.createSmart, dismiss: { lists.save = nil })
      }
    }
  }
}
