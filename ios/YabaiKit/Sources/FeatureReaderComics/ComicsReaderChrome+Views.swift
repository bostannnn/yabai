import CoreModel
import FeatureReaderCore
import Observation
import SwiftUI

public enum ComicsReaderPhoneLayout {
  public static func showsPageStrip(width: Float, height: Float) -> Bool { width <= height }
  public static func titleLineCount(width: Float, height: Float) -> Int { width <= height ? 2 : 1 }
}
@MainActor @Observable final class ComicsReaderChromeState {
  var openPanel = ComicsReaderPanel.None
  func toggle(_ panel: ComicsReaderPanel) { openPanel = openPanel == panel ? .None : panel }
  func overlayChanged(visible: Bool) { if !visible { openPanel = .None } }
}
struct ComicsReaderChrome: View {
  let screen: ComicsReaderScreenState
  let currentPageIndexes: Set<Int>
  let layout: ComicReaderSpreadLayout
  private var window: CGSize { layout.window }
  var previewStrip: ComicPagePreviewStrip {
    ComicPagePreviewStrip(screen: screen, spreads: layout.spreads,
      enabled: screen.previewLoadingArmed && screen.currentPageLoaded)
  }
  @State private var state = ComicsReaderChromeState()
  var body: some View {
    let titles = comicReaderTitles(item: screen.item)
    ReaderChromeFrame(panelOpen: state.openPanel != .None, onDismissPanel: { state.openPanel = .None }) {
      ReaderTopBar(title: titles.title, subtitle: ComicsReaderPhoneLayout.titleLineCount(width: Float(window.width), height: Float(window.height)) == 2 ? titles.subtitle : nil,
        onBack: screen.lifecycle.close) {
        ReaderBarButton(.settings, onClick: { state.toggle(.Settings) }, active: state.openPanel == .Settings)
      }.environment(\.readerBarsOverDark, true)
    } dock: {
      if ComicsReaderPhoneLayout.showsPageStrip(width: Float(window.width), height: Float(window.height)) {
        ReaderDock(strip: {
          previewStrip
        }, row: { dockRow }).environment(\.readerBarsOverDark, true)
      } else {
        ReaderDock { dockRow }.environment(\.readerBarsOverDark, true)
      }
    } panels: { slot in
      if state.openPanel == .Pages {
        ComicPagesPanel(screen: screen, currentPageIndexes: currentPageIndexes, isOpen: true, slot: slot, onDismiss: { state.openPanel = .None })
      }
      if state.openPanel == .Settings, let reader = screen.reader {
        ComicsReaderPreferencesSheet(reader: reader, pageNumbersVisible: screen.pageNumbersVisible, isOpen: true, slot: slot,
          onDismiss: { state.openPanel = .None }, onPageNumbersVisibleChanged: { screen.pageNumbers.setVisible(visible: $0) })
      }
    }.onChange(of: screen.overlay.isVisible, initial: true) { _, visible in state.overlayChanged(visible: visible) }
  }
  @ViewBuilder private var dockRow: some View {
    ReaderBarButton(.pages, onClick: { state.toggle(.Pages) }, active: state.openPanel == .Pages)
    slider
  }
  var slider: ReaderDockProgress {
    ReaderDockProgress(progress: screen.progressFraction, percentLabel: (try? comicPercentLabel(progress: screen.progressFraction)) ?? "",
      positionLabel: comicDockPositionLabel(pageIndexes: currentPageIndexes, pageCount: screen.pages.count),
      page: (screen.reader?.currentPage ?? 0) + 1, pageCount: screen.pages.count,
      pageValue: comicPagesPositionLabel(pageIndexes: currentPageIndexes, pageCount: screen.pages.count),
      onPageTurn: adjustPage,
      readingDirection: comicProgressBarDirection(readerMode: screen.reader?.readerMode ?? .paged, readingDirection: screen.reader?.readingDirection ?? .ltr),
      onProgressSelected: { value in
        guard let index = try? comicRoundToInt(value * Float(max(0, screen.pages.count - 1))) else { return }
        try? screen.selectPage(index)
      })
  }
  private func adjustPage(_ target: PageCurlTarget) {
    guard let reader = screen.reader else { return }
    let step = target == .Next ? 1 : -1
    if reader.readerMode == .verticalScroll {
      let next = reader.currentPage + step
      guard screen.pages.indices.contains(next) else { return }
      try? screen.selectPage(next)
      return
    }
    let current = layout.spreads.indexOfPage(pageIndex: reader.pagedResumePage, segment: reader.resumeSegment)
    let next = current + step
    guard layout.spreads.indices.contains(next) else { return }
    let position = layout.spreads[next].settledReadingPosition(currentPage: reader.currentPage, pageCount: screen.pages.count)
    try? reader.onPageSettled(pageIndex: position.pageIndex, resumeAnchorPage: position.resumeAnchorPage, segment: position.segment)
  }
}
