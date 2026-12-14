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
