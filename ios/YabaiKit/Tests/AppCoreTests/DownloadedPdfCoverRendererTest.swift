@testable import AppCore
import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import Testing

struct DownloadedPdfCoverRendererTest {
  private let dir: CoverDirectory
  private let renderer = CoreGraphicsDownloadedPdfCoverRenderer()
  init() throws { dir = try CoverDirectory() }

  private func page(crop: CGRect? = nil, rotation: Int = 0, locked: Bool = false) throws -> URL {
    let url = dir.cache.appendingPathComponent("page.pdf")
    var media = CGRect(x: 0, y: 0, width: 600, height: 800)
    let options: CFDictionary? = locked ? [kCGPDFContextOwnerPassword as String: "owner",
                                          kCGPDFContextUserPassword as String: "reader"] as CFDictionary : nil
    let pdf = try #require(CGContext(url as CFURL, mediaBox: &media, options))
    var properties: [String: Data] = [:]
    if var crop { properties[kCGPDFContextCropBox as String] = withUnsafeBytes(of: &crop) { Data($0) } }
    pdf.beginPDFPage(properties as CFDictionary)
    pdf.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
    pdf.fill(media)
    if let crop {
      pdf.setFillColor(red: 0, green: 1, blue: 0, alpha: 1)
      pdf.fill(crop.intersection(media))
    }
    pdf.endPDFPage()
    pdf.closePDF()
    if rotation != 0 {
      let document = try #require(PDFDocument(url: url))
      try #require(document.page(at: 0)).rotation = rotation
      try #require(document.write(to: url))
    }
    return url
  }

  private func render(_ url: URL) async throws -> CGImage {
    let data = try #require(try await renderer.coverBytes(uri: url))
    let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
    return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
  }

  private func pixel(_ image: CGImage, _ x: Int, _ y: Int) throws -> [UInt8] {
    var rgba = [UInt8](repeating: 0, count: 4)
    try rgba.withUnsafeMutableBytes { bytes in
      let context = try #require(CGContext(data: bytes.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
        bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
      context.draw(image, in: CGRect(x: -x, y: -y, width: image.width, height: image.height))
    }
    return rgba
  }

  @Test func finding1FullBleedArtworkFillsEnlargedCover() async throws {
    let image = try await render(page())
    #expect(image.width == 900 && image.height == 1200)
    #expect(try pixel(image, 90, 600) == [255, 0, 0, 255])
    #expect(try pixel(image, 898, 1198) == [255, 0, 0, 255])
  }

  @Test func finding4CropExcludesRedMargins() async throws {
    let image = try await render(page(crop: CGRect(x: 100, y: 200, width: 400, height: 400)))
    #expect(image.width == 1200 && image.height == 1200)
    for x in [2, image.width / 4, image.width - 3] {
      #expect(try pixel(image, x, image.height / 2) == [0, 255, 0, 255])
    }
  }

  @Test func finding4RotatedCropIntersectsMediaAndTruncatesShortEdge() async throws {
    let image = try await render(page(crop: CGRect(x: 101, y: 190, width: 600, height: 700), rotation: 90))
    // Effective 499 x 610 pt, rotated. 499 * (1200 / 610) = 981.63...
    #expect(image.width == 1200 && image.height == 981)
    #expect(try pixel(image, 2, 2) == [0, 255, 0, 255])
    #expect(try pixel(image, image.width - 3, image.height - 3) == [0, 255, 0, 255])
  }

  @Test func finding6LockedPdfThrows() async throws {
    let url = try page(locked: true)
    let document = try #require(CGPDFDocument(url as CFURL))
    try #require(document.isEncrypted && !document.isUnlocked)
    await #expect(throws: CocoaError(.fileReadNoPermission)) { try await renderer.coverBytes(uri: url) }
  }

  @Test func finding6OpenDocumentWithZeroPagesReturnsNil() throws {
    let document = PDFDocument()
    try #require(document.pageCount == 0)
    #expect(try renderer.coverBytes(document: document) == nil)
  }
}
