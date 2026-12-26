import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import SwiftUI
import Synchronization
import Testing
@testable import FeatureReaderPDF

@MainActor struct AddedPdfIntegrationTest {
  @Test("Added: real render effect keeps successful same-page image when higher-resolution render fails")
  func addedRenderEffect() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let image = try pdfImage(), calls = Mutex<[Int]>([])
    let state = PdfReaderScreenState(item: pdfItem(), scope: scope, sleep: { _ in }, renderer: { _, index, edge in
      calls.withLock { $0.append(edge) }
      return edge == 2200 ? .Ready(.init(bitmap: image, pageIndex: index)) : .Error("Unable to open this PDF.")
    })
    state.setDocument(.Ready(URL(fileURLWithPath: "/tmp/pdf-rerender.pdf")))
    state.installInfo(.Ready(pageCount: 2)); try await state.render()
    state.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    let viewport = try #require(state.viewport)
    viewport.zoomTo(targetScale: 5, focalPoint: .zero, resetOffsetAtMinimum: false)
    try await state.requestRender(); try await state.render()
    #expect(calls.withLock { $0 } == [2200, 4096])
    #expect(state.page.ready?.bitmap === image && state.firstPageShown)
  }
  @Test("Added: canceled debounce never upgrades resolution")
  func addedCancelledDebounce() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let entered = Mutex(false)
    let state = PdfReaderScreenState(item: pdfItem(), scope: scope, sleep: { delay in
      #expect(delay == 180); entered.withLock { $0 = true }; try await Task.sleep(for: .seconds(10))
    })
    state.installInfo(.Ready(pageCount: 2))
    state.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    state.configureViewport(size: .init(width: 852, height: 393), landscape: true, displayScale: 3)
    let task = Task { try await state.requestRender() }
    try await pdfEventually { entered.withLock { $0 } }
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(state.renderLongEdgePx == 2200)
  }
  @Test("Added: factory selects only PDF and uses the shared immersive format factory")
  func addedFactory() {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let factory = pdfReaderFactory(sessionStore: PdfStore(), scope: scope)
    #expect(factory.chrome == .Immersive && factory.supports(item: pdfItem()))
    var epub = pdfItem(); epub.format = .EPUB
    #expect(!factory.supports(item: epub))
  }
  @Test("Added: double tap toggles 1x and 2x; pinch respects PDF 5x maximum")
  func addedZoom() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let sleeps = PdfTapSleep()
    let state = PdfReaderScreenState(item: pdfItem(), scope: scope, clock: PdfFastClock(), sleep: sleeps.sleep)
    state.installInfo(.Ready(pageCount: 2))
    state.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    state.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    let viewport = try #require(state.viewport)
    for (time, expected) in [(Int64(0), Float(2)), (1000, 1)] {
      state.touch.receive([pdfPointer(200, 400, time: time)])
      state.touch.receive([pdfPointer(200, 400, pressed: false, time: time + 10)])
      state.touch.receive([pdfPointer(200, 400, time: time + 100)])
      state.touch.receive([pdfPointer(200, 400, pressed: false, time: time + 110)])
      try await pdfEventually { abs(viewport.scale - expected) < 0.001 }
      // Let the last animation frame finish before beginning the next gesture.
      for _ in 0..<20 { await Task.yield() }
    }
    state.touch.receive([pdfPointer(150, 400, time: 2000)])
    state.touch.receive([pdfPointer(150, 400, time: 2010), pdfPointer(250, 400, time: 2010, id: 2)])
    state.touch.receive([pdfPointer(-500, 400, time: 2030), pdfPointer(900, 400, time: 2030, id: 2)])
    #expect(viewport.scale == 5 && state.pager.position == 0)
    state.touch.receive([pdfPointer(-500, 400, pressed: false, time: 2050), pdfPointer(900, 400, pressed: false, time: 2050, id: 2)])
    state.dispose()
  }
  @Test("Added: actual viewport renders fitted portrait page and landscape top at the padded edges")
  func addedViewportPixels() throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let state = PdfReaderScreenState(item: pdfItem(), scope: scope)
    state.installInfo(.Ready(pageCount: 2))
    state.acceptRender(.Ready(.init(bitmap: try pdfImage(), pageIndex: 0)), targetPage: 0)
    for (width, height) in [(393, 852), (852, 393)] {
      let landscape = width > height
      state.configureViewport(size: .init(width: width, height: height), landscape: landscape, displayScale: 3)
      let image = try #require(ImageRenderer(content: PdfPageViewport(screen: state,
        window: .init(width: width, height: height), displayScale: 3).frame(width: CGFloat(width), height: CGFloat(height))).cgImage)
      #expect(image.width == width && image.height == height)
      #expect(try pdfPixel(image, x: width / 2, y: height / 2)[0] > 245)
      let surround = try pdfPixel(image, x: 1, y: height / 2)
      #expect(surround[3] == 255 && surround.prefix(3).allSatisfy { $0 < 90 })
      if landscape {
        #expect(try pdfPixel(image, x: width / 2, y: height - 5) == surround)
        #expect(try pdfPixel(image, x: width / 2, y: height - 20)[0] > 245)
      }
    }
  }
}
private struct PdfTapSleep: Sendable {
  func sleep(_ milliseconds: Int64) async throws { try await Task.sleep(for: .seconds(10)) }
}
