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

  @MainActor init(_ route: LibraryRoute) {
    context = textKey(route.ui.libraryBrowseContextKey)
    let screen = route.series?.screen ?? route.home
    filters = screen?.saved
    selection = screen?.selectionMode == true ? screen?.selectedIds.map(textKey) : nil
    homeShelf = route.shelves.zone.saved
    shelf = route.browser?.saved
    book = route.book.isPresented ? route.book.saved : nil
    pending = route.pendingBook.flatMap { $0.downloads ? nil : textKey($0.id) }
  }

  @MainActor func restore(_ route: LibraryRoute) {
    let ui = route.ui
    guard context == textKey(ui.libraryBrowseContextKey) else { return }
    if let homeShelf { route.shelves.zone.saved = homeShelf }
    guard ui.topLevel == .Library else { return }
    let screen = route.series?.screen ?? route.home
    if let filters { screen?.saved = filters }
    if let selection {
      screen?.restoreSelection(selection.map { String(decoding: $0, as: UTF16.self) })
    }
    if let shelf, let kind = LibraryShelfBrowserKind(rawValue: shelf.kind), route.browser == nil {
      route.savedBrowser = shelf
      route.showShelf(kind)
    }
    if let book, !route.book.isPresented {
      route.book.restore(book, items: ui.sourceItems + ui.items + ui.libraryShelvesState.allItems())
      route.configure(route.book)
    }
    if let pending, route.pendingBook == nil {
      route.pendingBook = (String(decoding: pending, as: UTF16.self), false)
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
