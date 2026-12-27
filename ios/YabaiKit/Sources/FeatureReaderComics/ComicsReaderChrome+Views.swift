import CoreModel
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct ComicsReaderChrome: View {
  let screen: ComicsReaderScreenState
  let reader: ComicsReaderState
  let layout: ComicReaderSpreadLayout
  let safeArea: ReaderFrameInsets

  var body: some View {
    let titles = comicReaderTitles(item: screen.item)
    ReaderControlsFrame(panel: screen.panel, landscape: layout.landscape, safeArea: safeArea, darkBars: true) {
      LoopReaderAction("left", "Back to library", "reader-back", action: screen.lifecycle.close)
      LoopReaderHeading(title: titles.title, subtitle: titles.subtitle)
        .accessibilityIdentifier("reader-title")
      ComicSettingsAction { screen.panel = .settings }
    } dock: {
      ComicDock(screen: screen, layout: layout)
    } panels: { slot in
      ComicPagesPanel(screen: screen, position: layout.position, slot: slot, spreads: layout.spreads)
      ComicsReaderPreferencesSheet(reader: reader, pageNumbersVisible: screen.pageNumbersVisible,
        isOpen: screen.panel == .settings, slot: slot, onDismiss: { screen.panel = .none },
        onPageNumbersVisibleChanged: { screen.pageNumbers.setVisible(visible: $0) })
    }
  }
}

/// Resolve the accent inside the frame's dark theme, including in Paper.
private struct ComicSettingsAction: View {
  @Environment(\.loopColors) private var colors
  let action: () -> Void
  var body: some View {
    AppCoverButton("Reading settings", action: action) {
      LoopGlyph("refineY", size: AppLayout.settingsIcon)
        .foregroundStyle(colors.action)
        .frame(width: AppLayout.minimumTouch, height: AppLayout.minimumTouch)
    }.accessibilityIdentifier("reader-settings")
  }
}

/// Scrubbing updates only this dock. The reader and Finish always use the settled position.
struct ComicDock: View {
  let screen: ComicsReaderScreenState
  let layout: ComicReaderSpreadLayout
  @State private var preview: Float?
  private let stripIDs: [[UInt16]]

  init(screen: ComicsReaderScreenState, layout: ComicReaderSpreadLayout) {
    self.screen = screen
    self.layout = layout
    // Keep identity construction out of drag updates.
    stripIDs = layout.landscape ? [] : layout.spreads.map { textKey(comicSpreadPreviewStateKey(spread: $0)) }
  }

  var stripVisible: Bool { !layout.landscape && screen.panel != .pages }
  var reversed: Bool {
    comicProgressBarDirection(readerMode: screen.reader?.readerMode ?? .paged,
      readingDirection: screen.reader?.readingDirection ?? .ltr) == .rtl
  }
  var finish: (() -> Void)? {
    guard layout.position.atEnd else { return nil }
    return { screen.navigatePastEnd() }
  }

  func shown(at fraction: Float?) -> ComicDockPosition {
    guard let fraction else { return layout.position }
    let count = layout.position.pageCount
    let index = layout.spreadIndex[readerSeekPage(fraction, count)]
    return layout.spreads.comicDockPosition(spreadIndex: index, pageCount: count)
  }

  func previewStrip(_ shown: ComicDockPosition) -> ComicPagePreviewStrip {
    ComicPagePreviewStrip(screen: screen, spreads: layout.spreads, ids: stripIDs, selectedIndex: shown.spreadIndex,
      enabled: screen.previewLoadingArmed && screen.currentPageLoaded)
  }

  var body: some View {
    let shown = shown(at: preview)
    ReaderLoopDock(stripVisible: stripVisible) {
      previewStrip(shown)
    } row: {
      LoopReaderAction("grid", "Pages", "reader-pages") { screen.panel = .pages }
      ReaderDockSeek(position: preview ?? layout.position.position, percent: shown.percentLabel,
        label: shown.positionLabel, reversed: reversed, accessibilityValue: shown.pageValue,
        onPreview: { preview = $0 }, onSeek: seek, onStep: adjust)
      ReaderDockFinish(identifier: "comic-finish", action: finish)
    }
  }

  func seek(_ fraction: Float) {
    let page = readerSeekPage(fraction, layout.position.pageCount)
    let index = layout.spreadIndex[page]
    guard layout.spreads.indices.contains(index) else { return }
    try? screen.selectPage(page, spreads: [layout.spreads[index]])
  }

  func adjust(_ direction: AccessibilityAdjustmentDirection) {
    guard let reader = screen.reader else { return }
    let step: Int
    switch direction {
    case .increment: step = 1
    case .decrement: step = -1
    @unknown default: return
    }
    if reader.readerMode == .verticalScroll {
      let next = reader.currentPage + step
      guard screen.pages.indices.contains(next) else { return }
      try? screen.selectPage(next)
      return
    }
    let current = layout.spreadIndex[reader.pagedResumePage]
    let next = current + step
    guard layout.spreads.indices.contains(next) else { return }
    let position = layout.spreads[next].settledReadingPosition(currentPage: reader.currentPage, pageCount: screen.pages.count)
    try? reader.onPageSettled(pageIndex: position.pageIndex, resumeAnchorPage: position.resumeAnchorPage, segment: position.segment)
  }
}
