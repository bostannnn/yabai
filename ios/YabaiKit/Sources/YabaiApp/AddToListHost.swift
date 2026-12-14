import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import SwiftUI
import YabaiUI

@MainActor final class AddPresentation {
  let items: [ReadableItem]
  let host: AddToListHost
  weak var book: LibraryBookPageState?

  init(items: [ReadableItem], book: LibraryBookPageState?, graph: YabaiAppGraph) {
    self.items = items
    self.book = book
    host = .init(model: graph.lists, toast: graph.toasts.show)
  }
}

extension ListHosts {
  func presentAdd(_ items: [ReadableItem], from book: LibraryBookPageState? = nil) {
    guard !items.isEmpty else { return }
    add = AddPresentation(items: items, book: book, graph: graph)
    updateAdd()
  }

  func updateAdd() {
    guard let add else { return }
    if let book = add.book, !book.isPresented {
      self.add = nil
      return
    }
    let ui = graph.owner.uiState
    do {
      try add.host.update(
        items: add.items, libraryItems: ui.items,
        connectedSources: connectedListServers(ui))
    } catch { showError(error) }
  }
}

/// Installed inside each book sheet and once at the root for selection and menus.
/// Only the originating surface presents, including a book above Downloads.
struct AddToListPresenter: View {
  let lists: ListHosts
  var book: LibraryBookPageState?
  var body: some View {
    if let add = lists.add, add.book === book {
      EmptyPresenter().modifier(sheet(add))
    }
  }

  private func sheet(_ add: AddPresentation) -> AddToListSheet {
    @Bindable var host = add.host
    let close = { if lists.add === add { lists.add = nil } }
    var sheet = AddToListSheet(
      isPresented: Binding(get: { lists.add === add }, set: { if !$0 { close() } }),
      state: host.sheet, onSetInList: host.setInList,
      onNewList: { host.isNewListOpen = true }, onDismiss: close, onBack: book == nil ? nil : close)
    sheet.dialog = AnyView(
      EmptyPresenter().appDialog(isPresented: $host.isNewListOpen) {
        ListNameDialog(
          servers: host.choices.servers, subtitle: host.choices.subtitle,
          create: host.create, dismiss: { host.isNewListOpen = false })
      })
    return sheet
  }
}
