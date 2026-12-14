import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing
@testable import FeatureReaderPDF

@MainActor struct PdfReliabilityTests {
  private func screen(_ scope: ReaderTaskScope, store: PdfStore) throws -> PdfReaderScreenState {
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store,
      clock: PdfFastClock(), sleep: { _ in })
    screen.installInfo(.Ready(pageCount: 3))
    screen.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    screen.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    return screen
  }

  @Test func completionSurvivesLeaveAndReopensAtBeginning() {
    let scope = ReaderTaskScope(), store = PdfStore()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    screen.lifecycle.appear()
    screen.installInfo(.Ready(pageCount: 3))
    screen.navigateToPage(2)
    screen.navigateNext()
    screen.lifecycle.background()
    screen.lifecycle.foreground()
    screen.lifecycle.close()
    screen.lifecycle.disappear()
    #expect(store.writes.withLock { $0.map { $0.isFinished } } == [false, true])
    let reopened = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    reopened.installInfo(.Ready(pageCount: 3))
    #expect(reopened.currentPageIndex == 0 && !reopened.userNavigated)
    reopened.leave()
    #expect(store.getProgress(item: pdfItem())?.isFinished == true)
  }

  @Test func movingAwayFromCompletedPageResumesOrdinarySaves() {
    let scope = ReaderTaskScope(), store = PdfStore()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    screen.installInfo(.Ready(pageCount: 3))
    screen.navigateToPage(2)
    screen.navigateNext()
    screen.navigatePrevious()
    screen.leave()
    let progress = store.getProgress(item: pdfItem())
    #expect(progress?.isFinished == false && progress?.page == 1)
    let reopened = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    reopened.installInfo(.Ready(pageCount: 3))
    #expect(reopened.currentPageIndex == 1)
  }

  @Test func rotationAbandonsLiveDragAndIgnoresItsRemainingSamples() throws {
    let scope = ReaderTaskScope(), store = PdfStore()
    defer { scope.cancel() }
    let screen = try screen(scope, store: store)
    screen.touch.receive([pdfPointer(360)])
    screen.touch.receive([pdfPointer(60, time: 100)])
    try #require(screen.pager.isDragging)
    screen.configureViewport(size: .init(width: 852, height: 393), landscape: true, displayScale: 3)
    #expect(!screen.pager.isDragging && screen.pager.position == 0)
    screen.touch.receive([pdfPointer(800, time: 120)])
    screen.touch.receive([pdfPointer(100, time: 140)])
    #expect(!screen.pager.isDragging && screen.pager.visiblePages == [0])
    screen.touch.receive([pdfPointer(100, pressed: false, time: 150)])
    #expect(!screen.userNavigated && store.writes.withLock { $0.isEmpty })
    #expect(screen.viewport?.normalizedOffset.y == 1)
  }

  @Test func releasedSwipeAcrossRotationSettlesOnceAtTopOfNextPage() async throws {
    let scope = ReaderTaskScope(), store = PdfStore()
    defer { scope.cancel() }
    let screen = try screen(scope, store: store)
    screen.touch.receive([pdfPointer(350)])
    screen.touch.receive([pdfPointer(90, time: 100)])
    screen.touch.receive([pdfPointer(90, pressed: false, time: 120)])
    screen.configureViewport(size: .init(width: 852, height: 393), landscape: true, displayScale: 3)
    try await pdfEventually { screen.currentPageIndex == 1 }
    screen.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 1)), targetPage: 1)
    #expect(screen.viewport?.normalizedOffset.y == 1)
    #expect(screen.pager.visiblePages == [1] && screen.pager.translation(for: 1) == 0)
    #expect(store.writes.withLock { $0.count == 1 && $0.last?.page == 1 })
  }

  @Test func immediateSecondTouchCannotStrandUnstartedRelease() async throws {
    let scope = ReaderTaskScope(), store = PdfStore()
    defer { scope.cancel() }
    let screen = try screen(scope, store: store)
    screen.touch.receive([pdfPointer(350)])
    screen.touch.receive([pdfPointer(90, time: 100)])
    screen.touch.receive([pdfPointer(90, pressed: false, time: 120)])
    // Stay on the main actor until the next finger lands.
    screen.touch.receive([pdfPointer(200, time: 150, id: 2)])
    screen.touch.receive([pdfPointer(200, pressed: false, time: 170, id: 2)])
    try await pdfEventually { !screen.overlay.isVisible }
    #expect(screen.pager.visiblePages == [0] && screen.pager.position == 0)
    #expect(!screen.pager.isDragging && !screen.pager.isSettling && !screen.userNavigated)
    #expect(store.writes.withLock { $0.isEmpty })
  }

  @Test func returningBeforeNewBitmapArrivesRestoresLandscapeTop() throws {
    let scope = ReaderTaskScope()
    defer { scope.cancel() }
    let screen = try screen(scope, store: PdfStore())
    screen.configureViewport(size: .init(width: 852, height: 393), landscape: true, displayScale: 3)
    let viewport = try #require(screen.viewport)
    viewport.zoomTo(targetScale: 4, focalPoint: .zero, resetOffsetAtMinimum: false)
    screen.navigateNext()
    #expect(!screen.zoomLayout.isReady && viewport.scale == 1)
    screen.navigatePrevious()
    #expect(screen.zoomLayout.isReady && viewport.normalizedOffset.y == 1)
    #expect(screen.page.ready?.pageIndex == 0)
  }

  @Test func sameURLRetryDiscardsOldBitmapAndDelayedRender() async throws {
    let scope = ReaderTaskScope()
    defer { scope.cancel() }
    let gate = PdfRenderGate(), image = try pdfImage()
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope,
      documentUri: URL(fileURLWithPath: "/tmp/pdf-retry.pdf"),
      renderer: { _, index, _ in
        await gate.wait()
        return .Ready(.init(bitmap: image, pageIndex: index))
      }, inspector: { _, _ in .Ready(pageCount: 3) })
    try await screen.loadDocument()
    try await screen.inspect()
    screen.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    screen.acceptRender(.Ready(.init(bitmap: image, pageIndex: 0)), targetPage: 0)
    let previousKey = screen.renderKey
    let stale = Task { try await screen.render() }
    defer { gate.release(); stale.cancel() }
    try await pdfEventually { gate.entered }
    screen.retry()
    try await screen.loadDocument()
    try await screen.inspect()
    #expect(previousKey != screen.renderKey)
    #expect(!screen.firstPageShown && !screen.zoomLayout.isReady && screen.page.ready == nil)
    gate.release()
    try await stale.value
    #expect(screen.page.ready == nil && screen.openingStatus == .Opening(.Opening))
    screen.acceptRender(.Error("Unreadable"), targetPage: 0)
    #expect(screen.openingStatus == .Failed(.PdfUnreadable))
  }

  @Test func staleZoomRequestDoesNotAllocateLargerRasterAfterReset() async throws {
    let scope = ReaderTaskScope(), gate = PdfRenderGate()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sleep: { _ in await gate.wait() })
    screen.installInfo(.Ready(pageCount: 3))
    screen.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    screen.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    let viewport = try #require(screen.viewport)
    viewport.zoomTo(targetScale: 5, focalPoint: .zero, resetOffsetAtMinimum: false)
    let pending = Task { try await screen.requestRender() }
    defer { gate.release(); pending.cancel() }
    try await pdfEventually { gate.entered }
    viewport.reset()
    gate.release()
    try await pending.value
    #expect(screen.renderLongEdgePx == 2200)
  }

  @Test func rasterWorkIsBoundedAndCancelledJobsSkipDrawing() async throws {
    let foreground = PdfRasterWorker.worker(for: 2200)
    #expect(PdfRasterWorker.worker(for: 3200) === foreground)
    #expect(PdfRasterWorker.worker(for: 4096) === foreground)
    #expect(PdfRasterWorker.worker(for: 420) !== foreground)
    let cancelled = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try await foreground.draw {
        Issue.record("A cancelled render started a draw")
        return .Empty
      }
    }
    await #expect(throws: CancellationError.self) { try await cancelled.value }
    let url = try pdfFixture()
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(try await renderPdfPage(documentUri: url, pageIndex: 0, targetLongEdgePx: 4097) == .Error("Unable to open this PDF."))
  }
}

private final class PdfRenderGate: Sendable {
  private let started = Mutex(false)
  private let barrier = AsyncStream<Void>.makeStream()
  var entered: Bool { started.withLock { $0 } }
  func wait() async {
    started.withLock { $0 = true }
    for await _ in barrier.stream {}
  }
  func release() { barrier.continuation.finish() }
}
