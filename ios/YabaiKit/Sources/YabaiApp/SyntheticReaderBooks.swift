import AppCore
import CoreDatabase
import CoreModel
import CoreGraphics
import CoreText
import DataLocal
import FeatureReaderCore
import Foundation
import ImageIO
import ReadiumZIPFoundation
import UniformTypeIdentifiers

/// Generate outside Documents so all three books take the Files copy, probe and persistence path.
struct SyntheticReaderBooks: Sendable {
  private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  var book: URL { directory.appendingPathComponent("Harbour Lights.epub") }
  var pdf: URL { directory.appendingPathComponent("Channel Markers.pdf") }
  private static let pdfCount = 30
  var comic: URL { directory.appendingPathComponent("Signal Flags.cbz") }

  @concurrent func seed(into documents: LocalDocumentRepository, progress: ReadingProgressDao,
    epoch: Int64, history: (any JournalReadingSessionRecorder)? = nil,
    insertCatalogIfEmpty: @Sendable () async throws -> Bool) async throws -> Bool {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try await Self.writeBook(book)
    try await Self.writeComic(comic)
    try Self.writePDF(pdf)
    try Task.checkCancellation()
    guard try await insertCatalogIfEmpty() else { return false }
    guard let epub = try await documents.import(url: book), epub.format == .EPUB,
      let document = try await documents.import(url: pdf), document.format == .PDF,
      let cbz = try await documents.import(url: comic), cbz.format == .CBZ
    else { throw CocoaError(.fileReadCorruptFile) }

    // A PAGE bookmark on the first page is "Just started" and excluded from
    // In progress. A percent-only seed keeps it on the shelf and the PDF
    // reader starts at index zero until its first real page turn.
    let start = #"{"href":"chapter3.xhtml","type":"application/xhtml+xml","locations":{"readingOrderIndex":2,"progression":0,"totalProgression":0.25}}"#
    try await progress.insertOrReplace(entity: ReaderProgressSnapshot(
      itemId: document.id, locatorType: .PERCENT, percent: 1 / Double(Self.pdfCount),
      updatedAtEpochMillis: epoch).toEntity())
    try await progress.insertOrReplace(entity: ReaderProgressSnapshot(
      itemId: epub.id, locatorType: .CFI, cfi: start, percent: 0.25, updatedAtEpochMillis: epoch + 1).toEntity())
    try await progress.insertOrReplace(entity: ReaderProgressSnapshot(
      itemId: cbz.id, locatorType: .PAGE, page: 11, percent: 0.30, updatedAtEpochMillis: epoch + 2).toEntity())
    #if DEBUG && targetEnvironment(simulator)
      if let history {
        // A whole year without activity between reading periods, plus varying daily page counts.
        let calendar = Calendar.current
        let now = Date()
        let count = min(10, calendar.component(.day, from: now))
        var dates = (0..<count).compactMap { calendar.date(byAdding: .day, value: -$0, to: now) }
        if let prior = calendar.date(byAdding: .year, value: -2, to: now) { dates.append(prior) }
        for (index, date) in dates.enumerated() {
          let pages = [4, 9, 6, 12, 3][index % 5]
          let spread = ProcessInfo.processInfo.arguments.contains("-YabaiMonochromeWalk")
          let session = spread ? date.addingTimeInterval(-Double((index * 5) % 23) * 3600) : date
          let end = Int64(session.timeIntervalSince1970 * 1000)
          try await history.recordReadingSession(input: .init(
            item: document, startedAtEpochMillis: end - Int64(pages * 45_000),
            endedAtEpochMillis: end, fromPage: 0, toPage: pages, pageCount: Self.pdfCount))
        }
      }
    #endif
    return true
  }

  private static func add(_ name: String, _ bytes: Data, to archive: ReadiumZIPFoundation.Archive) async throws {
    try Task.checkCancellation()
    try await archive.addEntry(with: name, type: .file, uncompressedSize: Int64(bytes.count),
      compressionMethod: .none) { offset, count in
      bytes.subdata(in: Int(offset)..<min(bytes.count, Int(offset) + count))
    }
  }

  private static func writeBook(_ url: URL) async throws {
    let archive = try await ReadiumZIPFoundation.Archive(url: url, accessMode: .create)
    func write(_ name: String, _ text: String) async throws {
      try await add(name, Data(text.utf8), to: archive)
    }
    try await write("mimetype", "application/epub+zip")
    try await write("META-INF/container.xml", """
      <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
        <rootfiles><rootfile full-path="package.opf" media-type="application/oebps-package+xml"/></rootfiles>
      </container>
      """)
    let chapters = 1...8
    let manifest = chapters.map { "<item id=\"c\($0)\" href=\"chapter\($0).xhtml\" media-type=\"application/xhtml+xml\"/>" }.joined()
    let spine = chapters.map { "<itemref idref=\"c\($0)\"/>" }.joined()
    try await write("package.opf", """
      <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
        <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
          <dc:identifier id="uid">urn:uuid:bb3eff7b-d435-474a-8fd5-7161b5659d00</dc:identifier>
          <dc:title>Harbour Lights</dc:title><dc:language>en</dc:language><dc:creator>Clara North</dc:creator>
          <meta property="dcterms:modified">2026-12-13T00:00:00Z</meta>
        </metadata>
        <manifest><item id="toc" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>\(manifest)</manifest>
        <spine>\(spine)</spine>
      </package>
      """)
    let links = chapters.map { "<li><a href=\"chapter\($0).xhtml\">Chapter \($0)</a></li>" }.joined()
    try await write("nav.xhtml", """
      <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
        <head><title>Contents</title></head><body><nav epub:type="toc"><ol>\(links)</ol></nav></body>
      </html>
      """)
    // W13 exercises a title page between two longer files. Other fixtures use equal chapters.
    let shortTitle = ProcessInfo.processInfo.arguments.contains("-YabaiShortEpubChapter")
    for chapter in chapters {
      let watches = shortTitle && chapter == 4 ? 1 : 24
      let paragraphs = (1...watches).map { watch -> String in
        #if DEBUG && targetEnvironment(simulator)
          if OfflineTranslationFixture.setup != nil {
            return "<p>\(OfflineTranslationFixture.paragraph)</p>"
          }
        #endif
        return """
        <p>Watch \(chapter).\(watch). A bell rang twice across the harbour. The last fishing boat slipped past the
        stone pier and turned towards the island. From the lantern room I could still see a trail of silver
        spreading behind it. I marked its course on the chart and waited for the tide.</p>
        """
      }.joined(separator: "\n")
      try await write("chapter\(chapter).xhtml", """
        <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="en">
          <head><title>Chapter \(chapter)</title></head><body><h1>Chapter \(chapter)</h1>\(paragraphs)</body>
        </html>
        """)
    }
  }

  private static func writeComic(_ url: URL) async throws {
    let archive = try await ReadiumZIPFoundation.Archive(url: url, accessMode: .create)
    for page in 1...40 {
      try Task.checkCancellation()
      try await add(String(format: "%02d.png", page), try autoreleasepool { try pageImage(page) }, to: archive)
    }
  }

  private static func pageImage(_ page: Int) throws -> Data {
    let bounds = CGRect(x: 0, y: 0, width: 800, height: 1200)
    guard let context = CGContext(data: nil, width: Int(bounds.width), height: Int(bounds.height),
      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw CocoaError(.fileWriteUnknown) }
    drawNumber(page, in: bounds, context: context)
    let data = NSMutableData()
    guard let image = context.makeImage(),
      let output = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
    else { throw CocoaError(.fileWriteUnknown) }
    CGImageDestinationAddImage(output, image, nil)
    guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
    return data as Data
  }

  private static func writePDF(_ url: URL) throws {
    let letter = CGRect(x: 0, y: 0, width: 612, height: 792)
    var media = letter
    guard let context = CGContext(url as CFURL, mediaBox: &media, nil) else { throw CocoaError(.fileWriteUnknown) }
    defer { context.closePDF() }
    for page in 1...pdfCount {
      try Task.checkCancellation()
      var box = letter
      switch page {
      case 2, 12, 22: box.size.width = 396
      case 3, 23: box.size = CGSize(width: 792, height: 612)
      default: break
      }
      let data = withUnsafeBytes(of: &box) { Data($0) }
      context.beginPDFPage([kCGPDFContextMediaBox as String: data] as CFDictionary)
      drawNumber(page, in: box, context: context)
      context.endPDFPage()
    }
  }

  private static func drawNumber(_ page: Int, in bounds: CGRect, context: CGContext) {
    context.setFillColor(CGColor(red: 0.06, green: page.isMultiple(of: 2) ? 0.25 : 0.4, blue: 0.46, alpha: 1))
    #if DEBUG && targetEnvironment(simulator)
    if page == 1 && ProcessInfo.processInfo.arguments.contains("-YabaiMonochromeWalk") {
      context.setFillColor(CGColor(gray: 0.035, alpha: 1))
    }
    #endif
    context.fill(bounds)
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(page), attributes: [
      .init(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica-Bold" as CFString, bounds.width * 0.55, nil),
      .init(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1),
    ]))
    let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    context.textPosition = CGPoint(x: bounds.midX - ink.midX, y: bounds.midY - ink.midY)
    CTLineDraw(line, context)
  }
}
