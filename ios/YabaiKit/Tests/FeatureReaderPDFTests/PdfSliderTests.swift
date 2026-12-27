import FeatureReaderCore
import Testing
@testable import FeatureReaderPDF

@MainActor @Test func pdfSliderTurnsOnePageAndStopsAtTheEnds() {
  let scope = ReaderTaskScope()
  defer { scope.cancel() }
  let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: PdfStore(),
    onCompletionRequested: { Issue.record("The slider should stop at the last page") })
  screen.installInfo(.Ready(pageCount: 300))
  screen.adjust(.decrement)
  #expect(screen.currentPageIndex == 0)
  screen.adjust(.increment)
  #expect(screen.currentPageIndex == 1)
  screen.navigateToPage(299)
  screen.adjust(.increment)
  #expect(screen.currentPageIndex == 299)
  screen.adjust(.decrement)
  #expect(screen.currentPageIndex == 298)
}

@MainActor @Test func twoPageVoiceOverAndLongPdfLabels() {
  let scope = ReaderTaskScope()
  defer { scope.cancel() }
  let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: PdfStore())
  screen.installInfo(.Ready(pageCount: 2))
  screen.adjust(.increment)
  #expect(screen.currentPageIndex == 1)
  screen.adjust(.decrement)
  #expect(screen.currentPageIndex == 0)
  #expect(PdfDockPosition(198, 200).percentLabel == "99%")
  #expect(PdfDockPosition(199, 200).percentLabel == "100%")
}
