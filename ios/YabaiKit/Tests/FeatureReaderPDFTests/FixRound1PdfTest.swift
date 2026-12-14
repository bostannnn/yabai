import CoreGraphics
import CoreModel
import FeatureReaderCore
import Foundation
import PDFKit
import Testing
@testable import FeatureReaderPDF

struct FixRound1PdfTest {
  @Test("Fix round 1: crop intersected with media sizes and draws only the cropped page")
  func cropBox() async throws {
    let media = CGRect(x: 0, y: 0, width: 600, height: 800)
    for crop in [CGRect(x: 100, y: 200, width: 400, height: 400),
                 CGRect(x: 100, y: 200, width: 600, height: 700)] {
      for rotation in [0, 90, 180, 270] {
        let url = try fixture(media: media, crop: crop, rotation: rotation)
        defer { try? FileManager.default.removeItem(at: url) }
        let stored = try #require(PDFDocument(url: url)?.page(at: 0)?.pageRef)
        #expect(stored.getBoxRect(.cropBox).intersection(media) == crop.intersection(media))
        let bitmap = try #require(try await renderPdfPage(documentUri: url, pageIndex: 0).ready).bitmap
        let square = crop.width == 400
        let width = square || rotation % 180 != 0 ? 2200 : 1833
        let height = square || rotation % 180 == 0 ? 2200 : 1833
        #expect(bitmap.width == width && bitmap.height == height)
        // Check the full raster: red outside the crop must never be displayed.
        let bytes = try #require(bitmap.dataProvider?.data) as Data
        let redPixels = bytes.withUnsafeBytes { raw in
          let pixels = raw.bindMemory(to: UInt8.self)
          var count = 0
          for y in 0..<bitmap.height {
            for x in 0..<bitmap.width {
              let offset = y * bitmap.bytesPerRow + x * 4
              if pixels[offset] > 200 && pixels[offset + 1] < 100 { count += 1 }
            }
          }
          return count
        }
        #expect(redPixels == 0)
        for (x, y) in [(1, 1), (bitmap.width - 2, bitmap.height - 2), (bitmap.width / 2, bitmap.height / 2)] {
          let pixel = try pdfPixel(bitmap, x: x, y: y)
          #expect(pixel[0] < 10 && pixel[1] > 245 && pixel[2] < 10 && pixel[3] == 255)
        }
      }
    }
  }

  @MainActor @Test("Fix round 1: count shrink is display clamping, not user navigation")
  func countShrink() async throws {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let store = PdfStore(saved: .init(itemId: pdfItem().id, locatorType: .PAGE, page: 5))
    let image = try pdfImage()
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store,
      clock: PdfFastClock(), renderer: { _, index, _ in .Ready(.init(bitmap: image, pageIndex: index)) })
    screen.setDocument(.Ready(URL(fileURLWithPath: "/tmp/pdf-fix-count.pdf")))
    screen.installInfo(.Ready(pageCount: 6))
    #expect(screen.currentPageIndex == 5 && !screen.userNavigated)
    #expect(store.writes.withLock { $0.isEmpty })
    screen.installInfo(.Ready(pageCount: 3))
    #expect(screen.currentPageIndex == 5)
    #expect(!screen.userNavigated)
    #expect(store.writes.withLock { $0.isEmpty })
    #expect(screen.pager.settledPage == 2 && screen.progress == 1)
    try await screen.render()
    screen.configureViewport(size: .init(width: 393, height: 852), landscape: false, displayScale: 3)
    #expect(screen.page.ready?.pageIndex == 2 && screen.zoomLayout.isReady)
    screen.acceptRender(.Error("rerender failed"), targetPage: 5)
    #expect(screen.page.ready?.bitmap === image)
    screen.pager.cancelDrag()
    #expect(screen.currentPageIndex == 5 && !screen.userNavigated)
    #expect(store.writes.withLock { $0.isEmpty })
    screen.installInfo(.Ready(pageCount: 6))
    #expect(screen.currentPageIndex == 5 && screen.pager.settledPage == 5)
    #expect(!screen.userNavigated && store.writes.withLock { $0.isEmpty })
    // A real backward swipe must still navigate and save exactly once.
    screen.touch.receive([pdfPointer(100)])
    screen.touch.receive([pdfPointer(340, time: 100)])
    screen.touch.receive([pdfPointer(340, pressed: false, time: 101)])
    try await pdfEventually { !store.writes.withLock { $0.isEmpty } }
    #expect(screen.currentPageIndex == 4 && screen.userNavigated)
    #expect(store.writes.withLock { $0.count == 1 && $0.last?.page == 4 })
  }

  @MainActor @Test("Fix round 1: a new count reruns guarded saving after restore")
  func countGrowth() {
    let scope = ReaderTaskScope(); defer { scope.cancel() }
    let store = PdfStore()
    let screen = PdfReaderScreenState(item: pdfItem(), scope: scope, sessionStore: store)
    screen.installInfo(.Ready(pageCount: 4))
    screen.navigateToPage(1)
    #expect(store.writes.withLock { $0.count == 1 && $0.last?.percent == 0.5 })
    screen.installInfo(.Ready(pageCount: 8))
    #expect(screen.currentPageIndex == 1 && screen.progress == 0.25)
    #expect(store.writes.withLock { $0.count == 2 && $0.last?.page == 1 && $0.last?.percent == 0.25 })
    #expect(store.pageCounts.withLock { $0 == [4, 8] })
  }

  @Test("Fix round 1: fractional page sizes truncate before Float raster rounding")
  func shortEdgeRounding() async throws {
    for rotation in [0, 90] {
      let url = try fixture(media: CGRect(x: 0, y: 0, width: 595.276, height: 841.89), rotation: rotation)
      defer { try? FileManager.default.removeItem(at: url) }
      let bitmap = try #require(try await renderPdfPage(documentUri: url, pageIndex: 0, targetLongEdgePx: 4096).ready).bitmap
      #expect(bitmap.width == (rotation == 0 ? 2898 : 4096))
      #expect(bitmap.height == (rotation == 0 ? 4096 : 2898))
      let corner = try pdfPixel(bitmap, x: bitmap.width - 2, y: bitmap.height - 2)
      #expect(corner[0] < 10 && corner[1] > 245 && corner[2] < 10)
    }
  }

  private func fixture(media: CGRect, crop: CGRect? = nil, rotation: Int = 0) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
    var box = media
    let context = try #require(CGContext(url as CFURL, mediaBox: &box, nil))
    var properties: [String: Data] = [:]
    if var crop { properties[kCGPDFContextCropBox as String] = withUnsafeBytes(of: &crop) { Data($0) } }
    context.beginPDFPage(properties as CFDictionary)
    let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
    context.setFillColor(try #require(CGColor(colorSpace: space, components: [1, 0, 0, 1])))
    context.fill(media)
    context.setFillColor(try #require(CGColor(colorSpace: space, components: [0, 1, 0, 1])))
    context.fill(crop?.intersection(media) ?? media)
    context.endPDFPage(); context.closePDF()
    if rotation != 0 {
      let document = try #require(PDFDocument(url: url))
      try #require(document.page(at: 0)).rotation = rotation
      #expect(document.write(to: url))
    }
    return url
  }
}
