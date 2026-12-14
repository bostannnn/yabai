import CoreGraphics
import CoreModel
import FeatureReaderCore
import Foundation
import PDFKit
import Testing
@testable import FeatureReaderPDF

struct AddedPdfRenderingTest {
  @Test("Added: PDFKit page count, bucket pixels, aspect, rotation and centre colours")
  func addedRendering() async throws {
    let url = try pdfFixture(); defer { try? FileManager.default.removeItem(at: url) }
    #expect(try await inspectPdfDocument(item: pdfItem(), documentUri: url) == .Ready(pageCount: 3))
    for (index, edge, width, height, channel) in [(0, 2200, 1467, 2200, 0), (1, 3200, 3200, 1600, 1), (2, 4096, 4096, 2731, 2)] {
      let result = try await renderPdfPage(documentUri: url, pageIndex: index, targetLongEdgePx: edge)
      let ready = try #require(result.ready)
      #expect(ready.bitmap.width == width && ready.bitmap.height == height)
      #expect(max(ready.bitmap.width, ready.bitmap.height) == edge)
      let pixel = try pdfPixel(ready.bitmap, x: width / 2, y: height / 2)
      #expect(pixel[channel] > 245 && pixel[3] == 255)
      #expect(pixel[(channel + 1) % 3] < 10)
      #expect(ready.contentDescription == "PDF page \(index + 1)")
      // Rotation moves the yellow lower-left square to upper-left (90° clockwise).
      if index == 2 {
        let corner = try pdfPixel(ready.bitmap, x: 100, y: height - 100)
        #expect(corner[0] > 245 && corner[1] > 245 && corner[2] < 10)
      }
    }
    let preview = try #require(try await renderPdfPage(documentUri: url, pageIndex: 99, targetLongEdgePx: 420).ready)
    #expect(preview.pageIndex == 2 && max(preview.bitmap.width, preview.bitmap.height) == 420)
  }
  @Test("Added: missing, corrupt and password-locked documents keep Kotlin failure kinds")
  func addedFailures() async throws {
    let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    #expect(try await inspectPdfDocument(item: pdfItem(), documentUri: missing) == .Error(.LocalFileGone))
    #expect(try await inspectPdfDocument(item: pdfItem(.KAVITA), documentUri: missing) == .Error(.DownloadGone))
    try Data("corrupt PDF".utf8).write(to: missing)
    defer { try? FileManager.default.removeItem(at: missing) }
    #expect(try await inspectPdfDocument(item: pdfItem(), documentUri: missing) == .Error(.PdfUnreadable))
    #expect(try await renderPdfPage(documentUri: missing, pageIndex: 0) == .Error("Unable to open this PDF."))
    let locked = try pdfFixture(locked: true); defer { try? FileManager.default.removeItem(at: locked) }
    #expect(try #require(PDFDocument(url: locked)).isLocked)
    #expect(try await inspectPdfDocument(item: pdfItem(), documentUri: locked) == .Error(.PdfUnreadable))
    #expect(try await renderPdfPage(documentUri: locked, pageIndex: 0) == .Error("Unable to open this PDF."))
  }
  @Test("Added: blank Quartz PDF renders an opaque white page")
  func addedBlankPage() async throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
    var box = CGRect(x: 0, y: 0, width: 10, height: 10)
    let context = try #require(CGContext(url as CFURL, mediaBox: &box, nil))
    context.beginPDFPage(nil); context.endPDFPage(); context.closePDF()
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(try await inspectPdfDocument(item: pdfItem(), documentUri: url) == .Ready(pageCount: 1))
    let page = try #require(try await renderPdfPage(documentUri: url, pageIndex: 0, targetLongEdgePx: 420).ready)
    #expect(try pdfPixel(page.bitmap, x: 210, y: 210) == [255, 255, 255, 255])
  }
  @Test("Added: unrepresentable or invalid raster dimensions fail without a Swift integer trap")
  func addedInvalidRenderSize() async throws {
    let url = try pdfFixture(); defer { try? FileManager.default.removeItem(at: url) }
    for size in [0, -1, Int.max] {
      #expect(try await renderPdfPage(documentUri: url, pageIndex: 0, targetLongEdgePx: size) == .Error("Unable to open this PDF."))
    }
  }
  @Test("Added: cancelled render propagates cancellation")
  func addedCancellation() async throws {
    let url = try pdfFixture(); defer { try? FileManager.default.removeItem(at: url) }
    let task = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try await renderPdfPage(documentUri: url, pageIndex: 0)
    }
    await #expect(throws: CancellationError.self) { try await task.value }
  }
}
