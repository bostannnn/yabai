import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing
import YabaiUI
@testable import FeatureReaderPDF

@MainActor struct AddedPdfPhoneTest {
  func screen(scope: ReaderTaskScope, pageCount: Int = 4, completion: @escaping () -> Void = {}) throws -> PdfReaderScreenState {
    let value = PdfReaderScreenState(item: pdfItem(), scope: scope, clock: PdfFastClock(), sleep: { _ in }, onCompletionRequested: completion)
    value.installInfo(.Ready(pageCount: pageCount))
    value.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    value.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    return value
  }
  @Test("PDF geometry survives a delayed first render and a resize during a page turn")
  func layoutBeforeBitmap() throws {
    let scope = ReaderTaskScope()
    defer { scope.cancel() }
    let state = PdfReaderScreenState(item: pdfItem(), scope: scope)
    state.configureViewport(size: .init(width: 390, height: 844), landscape: false, displayScale: 3)
    state.installInfo(.Ready(pageCount: 4))
    #expect(!state.zoomLayout.isReady)
    let bitmap = try pdfImage()
    state.acceptRender(.Ready(.init(bitmap: bitmap, pageIndex: 0)), targetPage: 0)
    #expect(state.zoomLayout.isReady)
    #expect(state.zoomLayout.contentSize.width == 366)
    state.navigateNext()
    state.configureViewport(size: .init(width: 820, height: 1180), landscape: false, displayScale: 2)
    state.acceptRender(.Ready(.init(bitmap: bitmap, pageIndex: 1)), targetPage: 1)
    #expect(state.zoomLayout.isReady)
    #expect(state.zoomLayout.contentSize.width == 796)
  }

  @Test("Added: iPhone 16 portrait strip is 66, landscape has none; scale-three render bucket")
  func addedPhoneLayout() {
    let scope = ReaderTaskScope()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope)
    screen.installInfo(.Ready(pageCount: 2))
    let portrait = PdfDock(screen: screen, ids: [0, 1], portrait: true)
    #expect(portrait.stripVisible && LoopPageLayout.thumbHeight == 66)
    #expect(!PdfDock(screen: screen, ids: [0, 1], portrait: false).stripVisible)
    screen.togglePages()
    #expect(!portrait.stripVisible)
    screen.dismissPages()
    #expect(portrait.stripVisible)
    let layout = pdfPhonePageZoomLayout(viewportSize: .init(width: 393, height: 852), imageSize: .init(width: 595, height: 842), landscape: false)
    #expect(layout.contentSize.width == 369)
    #expect(abs(layout.contentSize.height - 522.1815) < 0.001)
    #expect(pdfRequiredRenderBucket(layout: layout, zoom: 1, displayScale: 3) == 2200)
    #expect(pdfRequiredRenderBucket(layout: layout, zoom: 2, displayScale: 3) == 3200)
  }
  @Test("Added: landscape A4 fits width, vertical scroll at 1x clamps, forward and back land on top")
  func addedLandscape() throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let state = try screen(scope: scope), viewport = try #require(state.viewport)
    state.configureViewport(size: .init(width: 852, height: 393), landscape: true, displayScale: 3)
    #expect(state.zoomLayout.contentSize.width == 828)
    #expect(abs(state.zoomLayout.contentSize.height - 1171.7244) < 0.001)
    let bound = pdfPhonePanLayout(pageLayout: state.zoomLayout, landscape: true).maxOffsets(scale: 1).y
    #expect(abs((393 - state.zoomLayout.contentSize.height) / 2 + bound - 12) < 0.001)
    #expect(viewport.scale == 1 && !viewport.isZoomed && viewport.offset.y == bound)
    #expect(viewport.canPan(panIntent: .init(x: 0, y: -1)))
    #expect(!viewport.canPan(panIntent: .init(x: 1, y: 0)))
    viewport.onPan(panChange: .init(x: 0, y: -10000)); #expect(viewport.offset.y == -bound)
    for index in [1, 0] {
      state.navigateToPage(index)
      state.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: index)), targetPage: index)
      #expect(viewport.offset.y == bound && viewport.scale == 1)
      viewport.onPan(panChange: .init(x: 0, y: -100))
    }
  }
  @Test("Added: landscape vertical drag stays scrolling even if horizontal displacement later dominates")
  func addedAxisLock() throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let state = try screen(scope: scope), viewport = try #require(state.viewport)
    state.configureViewport(size: .init(width: 852, height: 393), landscape: true, displayScale: 3)
    let top = viewport.offset.y
    state.touch.receive([pdfPointer(300, 200)])
    state.touch.receive([pdfPointer(301, 180, time: 20)])
    state.touch.receive([pdfPointer(100, 160, time: 40)])
    state.touch.receive([pdfPointer(100, 160, pressed: false, time: 50)])
    #expect(viewport.offset.y < top && viewport.scale == 1)
    #expect(state.pager.position == 0 && !state.userNavigated)
  }
  @Test("Added: taps retain zones at landscape 1x and become middle while zoomed")
  func addedTapZones() throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let state = try screen(scope: scope)
    state.configureViewport(size: .init(width: 852, height: 393), landscape: true, displayScale: 3)
    state.tap(.init(x: 840, y: 100)); #expect(state.currentPageIndex == 1 && state.userNavigated)
    state.tap(.init(x: 10, y: 100)); #expect(state.currentPageIndex == 0)
    let viewport = try #require(state.viewport)
    state.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    viewport.zoomTo(targetScale: 2, focalPoint: .zero, resetOffsetAtMinimum: false)
    let wasVisible = state.overlay.isVisible
    state.tap(.init(x: 840, y: 100))
    #expect(state.currentPageIndex == 0 && state.overlay.isVisible != wasVisible)
  }
  @Test("Added: unzoomed swipe turns and zoomed pan never turns")
  func addedSwipe() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let state = try screen(scope: scope)
    state.touch.receive([pdfPointer(340)])
    state.touch.receive([pdfPointer(100, time: 100)])
    #expect(state.pager.visiblePages == [0, 1])
    state.touch.receive([pdfPointer(100, pressed: false, time: 101)])
    try await pdfEventually { state.currentPageIndex == 1 }
    #expect(state.userNavigated)
    state.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 1)), targetPage: 1)
    let viewport = try #require(state.viewport)
    viewport.zoomTo(targetScale: 2, focalPoint: .init(x: 196, y: 426), resetOffsetAtMinimum: false)
    state.touch.receive([pdfPointer(340, time: 1000)])
    state.touch.receive([pdfPointer(100, time: 1100)])
    state.touch.receive([pdfPointer(100, pressed: false, time: 1101)])
    #expect(state.currentPageIndex == 1 && state.pager.position == 1 && viewport.offset.x < 0)
  }
  @Test("Added: last-page swipe matches pager velocity precedence and strict half-page threshold")
  func addedTerminalRule() async throws {
    #expect(!pdfTerminalSwipeCommits(distance: 0.5, physicalVelocity: -400))
    #expect(pdfTerminalSwipeCommits(distance: 0.501, physicalVelocity: -400))
    #expect(pdfTerminalSwipeCommits(distance: 0.01, physicalVelocity: -401))
    #expect(!pdfTerminalSwipeCommits(distance: 0.9, physicalVelocity: 401))
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    var finished = 0
    let state = try screen(scope: scope, pageCount: 1, completion: { finished += 1 })
    state.touch.receive([pdfPointer(300)])
    state.touch.receive([pdfPointer(280, time: 1000)])
    state.touch.receive([pdfPointer(280, pressed: false, time: 1200)])
    try await pdfEventually { !state.pager.isDragging && !state.pager.isSettling }
    #expect(finished == 0 && state.currentPageIndex == 0)
    state.touch.receive([pdfPointer(340, time: 2000)])
    state.touch.receive([pdfPointer(100, time: 3000)])
    state.touch.receive([pdfPointer(100, pressed: false, time: 3200)])
    try await pdfEventually { finished == 1 }
    #expect(state.currentPageIndex == 0 && state.pager.position == 0)
  }
  @Test("Added: left edge drag yields but a tap there still turns the page")
  func addedLeftEdge() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let state = try screen(scope: scope)
    state.navigateToPage(1)
    let touch = PdfReaderTouchController(screen: state, reservesSystemEdge: true)
    #expect(!touch.receive([pdfPointer(10)]))
    #expect(!touch.receive([pdfPointer(250, time: 100)]))
    touch.receive([pdfPointer(250, pressed: false, time: 101)])
    #expect(state.currentPageIndex == 1 && state.pager.position == 1)
    touch.receive([pdfPointer(10, time: 1000)])
    touch.receive([pdfPointer(10, pressed: false, time: 1020)])
    try await pdfEventually { state.currentPageIndex == 0 }
  }
  @Test("Added: neighbour during drag loads 420px preview, caches it and exposes the image")
  func addedNeighbourPreview() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let calls = Mutex<[Int]>([]), image = try pdfImage(width: 297, height: 420)
    let state = PdfReaderScreenState(item: pdfItem(), scope: scope, renderer: { _, index, edge in
      calls.withLock { $0.append(edge) }; return .Ready(.init(bitmap: image, pageIndex: index))
    })
    state.setDocument(.Ready(URL(fileURLWithPath: "/tmp/pdf-preview-test.pdf")))
    state.installInfo(.Ready(pageCount: 4)); state.pager.width = 393
    #expect(state.pager.beginDrag()); state.pager.drag(by: -100)
    #expect(state.pager.visiblePages == [0, 1])
    let cell = PdfPreviewItemState()
    try await cell.load(screen: state, index: 1)
    #expect(cell.result.ready?.bitmap === image)
    #expect(calls.withLock { $0 } == [420])
    try await cell.load(screen: state, index: 1)
    #expect(calls.withLock { $0 } == [420])
    #expect(state.previews.cache.get(pageIndex: 1)?.bitmap === image)
  }
  @Test("Added: preview LRU holds 64, touches reorder eviction and closed cache rejects writes")
  func addedLRU() throws {
    let cache = PdfPreviewBitmapCache(), image = try pdfImage(width: 1, height: 1)
    for index in 0..<64 { cache.put(pageIndex: index, state: .init(bitmap: image, pageIndex: index)) }
    #expect(cache.count == 64)
    #expect(cache.get(pageIndex: 0) != nil)
    cache.put(pageIndex: 64, state: .init(bitmap: image, pageIndex: 64))
    #expect(cache.count == 64 && cache.get(pageIndex: 1) == nil && cache.get(pageIndex: 0) != nil)
    cache.put(pageIndex: 2, state: .init(bitmap: image, pageIndex: 2))
    cache.put(pageIndex: 65, state: .init(bitmap: image, pageIndex: 65))
    #expect(cache.get(pageIndex: 3) == nil && cache.get(pageIndex: 2) != nil)
    cache.clear(); cache.put(pageIndex: 0, state: .init(bitmap: image, pageIndex: 0))
    #expect(cache.count == 0 && cache.get(pageIndex: 0) == nil)
  }
}
