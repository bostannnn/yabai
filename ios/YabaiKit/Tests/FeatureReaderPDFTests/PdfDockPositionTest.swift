import FeatureReaderCore
import Testing
@testable import FeatureReaderPDF

struct PdfDockPositionTest {
  @Test func `the first page counts towards progress but sits at the start of the track`() {
    let first = PdfDockPosition(0, 10)
    #expect(first.fraction == 0)
    #expect(first.percentLabel == "10%")
    #expect(first.label == "1 / 10")
    #expect(!first.canFinish)
  }

  @Test func `preview snaps the strip and both labels to the same page`() {
    let preview = PdfDockPosition(0, 10, preview: 0.24)
    #expect(preview.index == 2)
    #expect(preview.fraction == 2.0 / 9)
    #expect(preview.label == "3 / 10")
    #expect(preview.percentLabel == "30%")
    #expect(PdfDockPosition(2, 10).footer == "Page 3 of 10 · 30%")
  }

  @Test func `only the committed last page offers Finish even while scrubbing`() {
    let preview = PdfDockPosition(1, 10, preview: 1)
    #expect(preview.label == "10 / 10")
    #expect(preview.percentLabel == "100%")
    #expect(!preview.canFinish)
    #expect(PdfDockPosition(9, 10, preview: 0).canFinish)
    #expect(PdfDockPosition(9, 10).canFinish)
  }

  @Test func `a single page can finish and an unopened book cannot`() {
    let only = PdfDockPosition(0, 1)
    #expect(only.canFinish)
    #expect(only.percentLabel == "100%")
    #expect(only.fraction == 0)
    let empty = PdfDockPosition(0, 0)
    #expect(!empty.canFinish)
    #expect(empty.label.isEmpty)
    #expect(empty.percentLabel == "0%")
  }

  @MainActor @Test func finishUsesTheLastCommittedPageAndFlushesBeforeLeaving() throws {
    let scope = ReaderTaskScope(), store = PdfStore()
    defer { scope.cancel() }
    var completions = 0
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store,
      onCompletionRequested: {
        #expect(store.flushes.withLock { $0 } == 1)
        completions += 1
      })
    #expect(screen.finishAction == nil)
    screen.installInfo(.Ready(pageCount: 10))
    let dock = PdfDock(screen: screen, ids: Array(0..<10), portrait: true)
    #expect(dock.shown(at: 1).index == 9)
    #expect(screen.finishAction == nil && screen.currentPageIndex == 0)
    #expect(store.writes.withLock { $0.isEmpty })
    screen.seek(1)
    #expect(store.getProgress(item: screen.item)?.isFinished == false)
    let finish = try #require(screen.finishAction)
    finish()
    screen.leave()
    screen.dispose()
    let saved = try #require(store.getProgress(item: screen.item))
    #expect(saved.isFinished && saved.page == 9 && saved.percent == 1)
    #expect(store.pageCounts.withLock { $0 } == [10, 10])
    #expect(completions == 1)
  }
}
