import FeatureReaderCore
import Testing
@testable import FeatureReaderPDF

@MainActor @Test func pdfSliderTurnsOnePageAndStopsAtTheEnds() {
  let scope = ReaderTaskScope()
  defer { scope.cancel() }
  let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: PdfStore(),
    onCompletionRequested: { Issue.record("The slider should stop at the last page") })
  screen.installInfo(.Ready(pageCount: 300))
  let chrome = PdfReaderChrome(screen: screen, window: .init(width: 393, height: 852))
  chrome.dockRow.adjust(.decrement)
  #expect(screen.currentPageIndex == 0)
  chrome.dockRow.adjust(.increment)
  #expect(screen.currentPageIndex == 1)
  screen.navigateToPage(299)
  chrome.dockRow.adjust(.increment)
  #expect(screen.currentPageIndex == 299)
  chrome.dockRow.adjust(.decrement)
  #expect(screen.currentPageIndex == 298)
}
