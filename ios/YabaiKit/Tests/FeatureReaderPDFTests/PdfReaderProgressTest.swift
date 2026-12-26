import FeatureReaderCore
import Testing
@testable import FeatureReaderPDF

/// Exercise the Kotlin position cases through the screen's existing save and lifecycle paths.
@MainActor struct PdfReaderProgressTest {
  @Test func `Next on the last page survives immediate close and disposal and reopens at the beginning`() throws {
    let store = PdfStore(), scope = ReaderTaskScope()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    screen.lifecycle.appear()
    screen.installInfo(.Ready(pageCount: 4))
    screen.navigateToPage(3)
    screen.navigateNext()
    screen.lifecycle.close()
    let close = try #require(store.getProgress(item: screen.item))
    screen.lifecycle.disappear()
    screen.dispose()
    let dispose = try #require(store.getProgress(item: screen.item))
    #expect(close.isFinished && close == dispose)
    #expect(initialPdfPageIndex(savedProgress: dispose, pageCount: 4, openMode: .Default) == 0)
  }

  @Test func `single page finish survives the first autosave and backgrounding`() throws {
    let store = PdfStore(), scope = ReaderTaskScope()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    screen.lifecycle.appear()
    screen.installInfo(.Ready(pageCount: 1))
    let finish = try #require(screen.finishAction)
    finish()
    screen.persist()
    #expect(store.getProgress(item: screen.item)?.isFinished == true)
    screen.navigateToPage(1)
    screen.lifecycle.background()
    #expect(store.getProgress(item: screen.item)?.isFinished == true)
  }

  @Test func `moving back clears completion and returning to the final page alone does not finish`() throws {
    let store = PdfStore(), scope = ReaderTaskScope()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    screen.installInfo(.Ready(pageCount: 4))
    screen.navigateToPage(3)
    screen.navigateNext()
    screen.navigatePrevious()
    #expect(store.getProgress(item: screen.item)?.isFinished == false)
    screen.navigateNext()
    let last = try #require(store.getProgress(item: screen.item))
    #expect(!last.isFinished)
    #expect(initialPdfPageIndex(savedProgress: last, pageCount: 4, openMode: .Default) == 3)
  }

  @Test func `restoring without navigation and waiting for hydration do not rewrite progress`() {
    let store = PdfStore(saved: .init(itemId: pdfItem().id, locatorType: .PAGE, page: 3))
    let scope = ReaderTaskScope()
    defer { scope.cancel() }
    let restored = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    restored.installInfo(.Ready(pageCount: 4))
    restored.persist()
    #expect(restored.currentPageIndex == 3 && store.writes.withLock { $0.isEmpty })
    store.isHydratedFlow.set(false)
    let waiting = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    waiting.installInfo(.Ready(pageCount: 4))
    waiting.navigateToPage(1)
    waiting.persist()
    #expect(store.writes.withLock { $0.isEmpty })
  }
}
