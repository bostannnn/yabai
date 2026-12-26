import FeatureReaderCore
import SwiftUI

struct PdfDockPosition: Equatable, Sendable {
  let index: Int
  let count: Int
  let canFinish: Bool

  init(_ current: Int, _ count: Int, preview: Float? = nil) {
    self.count = count
    index = preview.map { readerSeekPage($0, count) } ?? current
    canFinish = count > 0 && current == count - 1
  }

  var fraction: Float { readerPagePosition(index, count) }
  var percentLabel: String { "\(Int((readerPagePercent(index, count) * 100).rounded()))%" }
  var label: String { count > 0 ? "\(index + 1) / \(count)" : "" }
  var accessibilityValue: String { pdfProgressLabel(currentPageIndex: index, pageCount: count) }
  var footer: String { "\(accessibilityValue) · \(percentLabel)" }
}

extension PdfReaderScreenState {
  var position: PdfDockPosition { PdfDockPosition(safePageIndex, pageCount) }
  var selectedPages: Set<Int> { pageCount > 0 ? [safePageIndex] : [] }

  func togglePages() {
    guard pageCount > 0 else { return }
    pagesOpen.toggle()
  }

  func dismissPages() { pagesOpen = false }

  func adjust(_ direction: AccessibilityAdjustmentDirection) {
    switch direction {
    case .increment: navigateToPage(safePageIndex + 1)
    case .decrement: navigateToPage(safePageIndex - 1)
    @unknown default: break
    }
  }

  func seek(_ fraction: Float) { navigateToPage(readerSeekPage(fraction, pageCount)) }

  var finishAction: (() -> Void)? {
    guard position.canFinish else { return nil }
    return { self.navigateNext() }
  }

  var showsZoomPill: Bool { viewport?.isZoomed == true && !pagesOpen }
  var showsPageNumber: Bool { pageNumbersVisible && pageCount > 0 && viewport?.isZoomed != true }

  var zoomWindow: ReaderZoomWindow {
    guard let viewport else { return .whole }
    // Landscape pan bounds include the end padding. The map describes just the paper.
    return readerZoomWindow(viewportSize: zoomLayout.viewportSize, contentSize: zoomLayout.contentSize,
                            scale: viewport.scale, offset: viewport.offset)
  }

  func wholePage() { viewport?.animateReset(coroutineScope: scope) }
}
