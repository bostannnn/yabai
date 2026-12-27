import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct ComicPagesPanel: View {
  let screen: ComicsReaderScreenState
  let position: ComicDockPosition
  let slot: ReaderPanelSlot
  var spreads: [ComicPageSpread]? = nil

  var body: some View {
    let pages = screen.pages
    ReaderPagesPanel(isOpen: screen.panel == .pages, ids: pages.map { textKey($0.id) },
      selectedPages: position.indexes, rightToLeft: screen.reader?.readingDirection == .rtl,
      slot: slot, footer: position.footer, identifier: ComicPagesPanelTag, currentIdentifier: ComicPagesCurrentTag,
      onDismiss: { screen.panel = .none }, onSelect: { try? screen.selectPage($0, spreads: spreads) }) { index in
        if pages.indices.contains(index) {
          ComicPickerPicture(screen: screen, page: pages[index])
        }
      }
  }
}

/// The grid requests each page immediately, independently of the strip's startup delay.
private struct ComicPickerPicture: View {
  let screen: ComicsReaderScreenState
  let page: ComicPageSpec
  @State private var state: ComicPreviewState

  init(screen: ComicsReaderScreenState, page: ComicPageSpec) {
    self.screen = screen; self.page = page
    _state = State(initialValue: ComicPreviewState(sleep: screen.sleep))
  }

  var body: some View {
    let spread = ComicPageSpread(id: page.id, pages: [.init(spec: page)], pageIndexes: [page.pageIndex],
      resumePageIndex: page.pageIndex, progressLabel: "")
    ComicPreviewPicture(page: page, result: state.results[page.id])
      .task { try? await state.observe(item: screen.item, spread: spread, source: screen.source) }
      .task(latest: state.version) {
        try? await state.load(item: screen.item, spread: spread, source: screen.source,
          enabled: true, retryUnavailable: false, coordinator: screen.coordinator)
      }
  }
}
