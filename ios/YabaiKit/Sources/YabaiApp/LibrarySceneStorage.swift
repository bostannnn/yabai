import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import SwiftUI

// Store IDs and the features' saved forms only. The new catalog supplies the
// books, actions and cover providers once the matching source has hydrated.
struct LibraryScene: Codable, Equatable {
  let context: [UInt16]
  let filters: LibraryScreenSavedState?
  let selection: [[UInt16]]?
  let homeShelf: LibraryShelvesSavedState?
  let shelf: LibraryShelfItemsSavedState?
  let book: LibraryBookPageSavedState?
  let pending: [UInt16]?
  let adding: [[UInt16]]?
  let fromBook: Bool?
  let newInAdd: Bool?

  @MainActor init(_ route: LibraryRoute) {
    context = textKey(route.ui.libraryBrowseContextKey)
    let screen = route.series?.screen ?? route.home
    filters = screen?.saved
    selection = screen?.selectionMode == true ? screen?.selectedIds.map(textKey) : nil
    let add = route.lists.add
    adding = add?.items.map { textKey($0.id) }
    fromBook = add.map { $0.book != nil }
    newInAdd = add?.host.isNewListOpen
    homeShelf = route.shelves.zone.saved
    shelf = route.browser?.saved
    book = route.book.isPresented ? route.book.saved : nil
    pending = route.pendingBook.flatMap {
      !$0.downloads && $0.matches(route.ui) ? textKey($0.id) : nil
    }
  }

  @MainActor func restore(_ route: LibraryRoute) {
    let ui = route.ui
    guard context == textKey(ui.libraryBrowseContextKey) else { return }
    if let homeShelf { route.shelves.zone.saved = homeShelf }
    guard ui.topLevel == .Library, ui.activeReader == nil else { return }
    let screen = route.series?.screen ?? route.home
    if let filters { screen?.saved = filters }
    if let selection {
      screen?.restoreSelection(selection.map { String(decoding: $0, as: UTF16.self) })
    }
    if let shelf, let kind = LibraryShelfBrowserKind(rawValue: shelf.kind), route.browser == nil {
      route.savedBrowser = shelf
      route.showShelf(kind)
    }
    guard route.pendingBook == nil, !route.book.isPresented, !route.downloadBook.isPresented,
      !route.graph.owner.isDownloadsSheetVisible
    else { return }
    if let book {
      route.book.restore(book, items: ui.sourceItems + ui.items + ui.libraryShelvesState.allItems())
      route.configure(route.book)
    }
    if let adding, route.lists.add == nil, fromBook != true || route.book.isPresented {
      let pool = ModelStringMap((ui.items + ui.sourceItems + ui.visibleItems).map { ($0.id, $0) })
      let items = adding.compactMap { pool[String(decoding: $0, as: UTF16.self)] }
      if items.count == adding.count {
        route.lists.presentAdd(items, from: fromBook == true ? route.book : nil)
        route.lists.add?.host.isNewListOpen = newInAdd == true
      }
    }
    if let pending, !route.book.isPresented {
      route.pendingBook = .init(
        id: String(decoding: pending, as: UTF16.self), source: ui.selectedSource, downloads: false)
      route.updateBooks()
    }
  }
}

struct LibrarySceneStorage: ViewModifier {
  let route: LibraryRoute
  @SceneStorage("library_scene") private var saved: Data?
  @State private var restored = false

  func body(content: Content) -> some View {
    content
      .onChange(of: route.ui.isSelectedSourceHydrated, initial: true) { _, hydrated in
        guard hydrated, !restored else { return }
        restored = true
        if let saved { (try? JSONDecoder().decode(LibraryScene.self, from: saved))?.restore(route) }
      }
      .onChange(of: LibraryScene(route)) { _, scene in
        if restored { saved = try? JSONEncoder().encode(scene) }
      }
  }
}
