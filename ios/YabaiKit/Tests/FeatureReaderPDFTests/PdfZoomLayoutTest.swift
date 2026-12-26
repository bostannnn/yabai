import FeatureReaderCore
import Testing
@testable import FeatureReaderPDF

struct PdfZoomLayoutTest {
  @Test func `page layout fits inside padded viewport`() {
    let layout = pdfPageZoomLayout(viewportSize: .init(width: 1000, height: 1000), imageSize: .init(width: 1000, height: 2000), contentPaddingPx: 20)
    #expect(layout.contentSize == .init(width: 480, height: 960))
    #expect(layout.viewportSize == .init(width: 1000, height: 1000))
  }
  @Test func `invalid page layout remains unavailable`() {
    #expect(!pdfPageZoomLayout(viewportSize: .init(width: 1000, height: 1000), imageSize: .zero, contentPaddingPx: 20).isReady)
  }
  @Test func `render resolution increases in bounded buckets`() {
    #expect(pdfRenderLongEdgeBucket(1000) == 2200)
    #expect(pdfRenderLongEdgeBucket(3000) == 3200)
    #expect(pdfRenderLongEdgeBucket(9000) == 4096)
  }
}

extension PdfZoomLayoutTest {
  @Test func `a whole page reaches the limiting edge of the window`() {
    let window = ReaderIntSize(width: 1200, height: 800)
    #expect(pdfPageZoomLayout(viewportSize: window, imageSize: .init(width: 500, height: 1000),
      contentPaddingPx: 0).contentSize == .init(width: 400, height: 800))
    #expect(pdfPageZoomLayout(viewportSize: window, imageSize: .init(width: 2000, height: 1000),
      contentPaddingPx: 0).contentSize == .init(width: 1200, height: 600))
  }

  @MainActor @Test func `a sharper render keeps the zoom and the map follows the pan`() throws {
    let viewport = try ReaderZoomViewportState(maximumScale: 5)
    let window = ReaderIntSize(width: 1000, height: 1000)
    viewport.updateLayout(newLayout: pdfPageZoomLayout(viewportSize: window, imageSize: window, contentPaddingPx: 0))
    viewport.onGesture(centroid: window.center, zoomChange: 2, panChange: .init(x: 250, y: 0))
    let before = viewport.window
    #expect(abs(before.left - 0.125) < 0.0001)
    #expect(abs(before.top - 0.25) < 0.0001)
    viewport.updateLayout(newLayout: pdfPageZoomLayout(viewportSize: window,
      imageSize: .init(width: 2000, height: 2000), contentPaddingPx: 0))
    #expect(viewport.scale == 2 && viewport.window == before)
  }

  @MainActor @Test(arguments: [false, true])
  func pillReplacesNumberUntilWholePageOrATurn(landscape: Bool) async throws {
    let scope = ReaderTaskScope()
    defer { scope.cancel() }
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, clock: PdfFastClock())
    let size = landscape ? ReaderIntSize(width: 852, height: 393) : ReaderIntSize(width: 393, height: 852)
    screen.installInfo(.Ready(pageCount: 3))
    screen.configureViewport(size: size, landscape: landscape, displayScale: 3)
    screen.acceptRender(.Ready(.init(bitmap: try pdfImage(width: 500, height: 1000), pageIndex: 0)), targetPage: 0)
    let viewport = try #require(screen.viewport)
    screen.overlay.hide()
    #expect(screen.showsPageNumber && !screen.showsZoomPill)
    if landscape {
      #expect(viewport.offset.y > 0)
      #expect(screen.zoomWindow.top == 0)
      #expect(abs(screen.zoomWindow.bottom - (393 - 12) / Float(1656)) < 0.0001)
      viewport.onPan(panChange: .init(x: 0, y: -100))
      #expect(screen.zoomWindow.top > 0 && !screen.showsZoomPill)
    }
    viewport.onGesture(centroid: size.center, zoomChange: 2, panChange: .init(x: 50, y: -50))
    #expect(!screen.showsPageNumber && screen.showsZoomPill)
    #expect(screen.zoomWindow.pageAspect == 0.5)
    let visible = screen.zoomWindow
    let height = screen.zoomLayout.contentSize.height * viewport.scale
    #expect(abs(visible.bottom - visible.top - Float(size.height) / height) < 0.0001)
    screen.acceptRender(.Ready(.init(bitmap: try pdfImage(width: 1000, height: 2000), pageIndex: 0)), targetPage: 0)
    #expect(viewport.scale == 2 && screen.zoomWindow == visible)
    screen.overlay.show()
    #expect(screen.showsZoomPill)
    screen.togglePages()
    #expect(!screen.showsZoomPill && !screen.showsPageNumber)
    screen.dismissPages()
    #expect(screen.showsZoomPill)
    screen.wholePage()
    try await pdfEventually { viewport.scale == 1 && viewport.offset == .zero }
    #expect(!screen.showsZoomPill && screen.showsPageNumber)
    viewport.onGesture(centroid: size.center, zoomChange: 2, panChange: .zero)
    screen.navigateNext()
    #expect(!screen.showsZoomPill && viewport.scale == 1 && viewport.offset == .zero)
    #expect(screen.position.label == "2 / 3")
  }
}
