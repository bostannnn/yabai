import CoreGraphics
import CoreModel
import FeatureReaderCore
import Foundation
import PDFKit

public enum PdfDocumentInfoState: Hashable, Sendable {
  case Loading, Ready(pageCount: Int), Error(ReaderOpenFailure)
}
public struct PdfReadyPage: Sendable, Hashable {
  public let bitmap: CGImage
  public let pageIndex: Int
  public init(bitmap: CGImage, pageIndex: Int) { self.bitmap = bitmap; self.pageIndex = pageIndex }
  public var contentDescription: String { "PDF page \(pageIndex + 1)" }
  public static func == (a: Self, b: Self) -> Bool { a.bitmap === b.bitmap && a.pageIndex == b.pageIndex }
  public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(bitmap)); hasher.combine(pageIndex) }
}
public enum PdfPageRenderState: Sendable, Equatable {
  case Empty, Loading, Ready(PdfReadyPage), Error(String)
  public var ready: PdfReadyPage? { if case .Ready(let page) = self { return page }; return nil }
  public var cacheKey: String {
    switch self {
    case .Empty: return "empty"
    case .Loading: return "loading"
    case .Ready(let page): return "page:\(page.pageIndex)"
    case .Error(let message): return "error:\(message)"
    }
  }
}
public enum PdfRenderDefaults {
  public static let longEdge = 2200
  public static let mediumLongEdge = 3200
  public static let maximumLongEdge = 4096
  public static let requestDebounceMillis: Int64 = 180
  public static let contentPadding: Float = 12
}
public func pdfPageZoomLayout(viewportSize: ReaderIntSize, imageSize: ReaderIntSize,
                              contentPaddingPx: Float) -> ReaderZoomLayout {
  guard viewportSize.width > 0, viewportSize.height > 0, imageSize.width > 0, imageSize.height > 0 else { return .Empty }
  let width = max(Float(viewportSize.width) - contentPaddingPx * 2, 1)
  let height = max(Float(viewportSize.height) - contentPaddingPx * 2, 1)
  let scale = min(width / Float(imageSize.width), height / Float(imageSize.height))
  return .init(viewportSize: viewportSize, contentSize: .init(width: Float(imageSize.width) * scale, height: Float(imageSize.height) * scale))
}
public func pdfPhonePageZoomLayout(viewportSize: ReaderIntSize, imageSize: ReaderIntSize,
                                   landscape: Bool) -> ReaderZoomLayout {
  let fit = pdfPageZoomLayout(viewportSize: viewportSize, imageSize: imageSize, contentPaddingPx: PdfRenderDefaults.contentPadding)
  guard landscape, fit.isReady else { return fit }
  let width = max(Float(viewportSize.width) - PdfRenderDefaults.contentPadding * 2, 1)
  return .init(viewportSize: viewportSize, contentSize: .init(width: width, height: width * Float(imageSize.height) / Float(imageSize.width)))
}
/// Include the two end paddings in the scrollable canvas, while render sizing uses only the page.
public func pdfPhonePanLayout(pageLayout: ReaderZoomLayout, landscape: Bool) -> ReaderZoomLayout {
  guard landscape, pageLayout.isReady, pageLayout.contentSize.height > Float(pageLayout.viewportSize.height) else { return pageLayout }
  return .init(viewportSize: pageLayout.viewportSize, contentSize: .init(width: pageLayout.contentSize.width,
    height: pageLayout.contentSize.height + 2 * PdfRenderDefaults.contentPadding))
}
public func pdfRenderLongEdgeBucket(_ requiredLongEdgePx: Int) -> Int {
  if requiredLongEdgePx <= PdfRenderDefaults.longEdge { return PdfRenderDefaults.longEdge }
  if requiredLongEdgePx <= PdfRenderDefaults.mediumLongEdge { return PdfRenderDefaults.mediumLongEdge }
  return PdfRenderDefaults.maximumLongEdge
}
public func pdfRequiredRenderBucket(layout: ReaderZoomLayout, zoom: Float, displayScale: Float) -> Int {
  let pixels = max(layout.contentSize.width, layout.contentSize.height) * zoom * displayScale
  guard pixels.isFinite, pixels < Float(PdfRenderDefaults.maximumLongEdge) else { return PdfRenderDefaults.maximumLongEdge }
  return pdfRenderLongEdgeBucket(Int(max(0, pixels).rounded()))
}

// Nonisolated async functions execute on the generic executor. Every call owns its PDFDocument;
// only the immutable CGImage crosses back to the main actor.
@concurrent public func inspectPdfDocument(item: ReadableItem, documentUri: URL) async throws -> PdfDocumentInfoState {
  try Task.checkCancellation()
  guard FileManager.default.isReadableFile(atPath: documentUri.path) else {
    return .Error(readerOpenFailureOf(error: CocoaError(.fileReadNoSuchFile), item: item))
  }
  guard let document = PDFDocument(url: documentUri), !document.isLocked else { return .Error(.PdfUnreadable) }
  try Task.checkCancellation()
  return document.pageCount > 0 ? .Ready(pageCount: document.pageCount) : .Error(.NoPdfPages)
}
/// Quartz drawing cannot be interrupted. Keep one full-size draw and one
/// thumbnail draw in flight, so rapid page changes cannot pile up rasters and
/// a strip of thumbnails never blocks the foreground page.
actor PdfRasterWorker {
  static let foreground = PdfRasterWorker()
  static let preview = PdfRasterWorker()

  static func worker(for edge: Int) -> PdfRasterWorker {
    edge <= PdfPreviewDefaults.renderLongEdge ? preview : foreground
  }

  func draw(_ operation: @Sendable () throws -> PdfPageRenderState) throws -> PdfPageRenderState {
    try Task.checkCancellation()
    return try autoreleasepool(invoking: operation)
  }
}

@concurrent public func renderPdfPage(documentUri: URL, pageIndex: Int,
                          targetLongEdgePx: Int = PdfRenderDefaults.longEdge) async throws -> PdfPageRenderState {
  try Task.checkCancellation()
  guard (1...PdfRenderDefaults.maximumLongEdge).contains(targetLongEdgePx) else { return .Error("Unable to open this PDF.") }
  return try await PdfRasterWorker.worker(for: targetLongEdgePx).draw {
    try drawPdfPage(documentUri: documentUri, pageIndex: pageIndex, targetLongEdgePx: targetLongEdgePx)
  }
}

private func drawPdfPage(documentUri: URL, pageIndex: Int, targetLongEdgePx: Int) throws -> PdfPageRenderState {
  guard let document = PDFDocument(url: documentUri), !document.isLocked else { return .Error("Unable to open this PDF.") }
  guard document.pageCount > 0 else { return .Error("This PDF has no pages.") }
  let index = clamped(pageIndex, 0, document.pageCount - 1)
  guard let page = document.page(at: index), let ref = page.pageRef else { return .Error("Unable to open this PDF.") }
  // PdfRenderer displays crop ∩ media (crop defaults to media), translated to the
  // origin with the document rotation, on opaque white.
  let box = ref.getBoxRect(.cropBox).intersection(ref.getBoxRect(.mediaBox))
  let rotated = abs(page.rotation % 180) == 90
  let pageWidth = rotated ? box.height : box.width
  let pageHeight = rotated ? box.width : box.height
  guard pageWidth.isFinite, pageHeight.isFinite, pageWidth > 0, pageHeight > 0 else { return .Error("Unable to open this PDF.") }
  // PDFium exposes integer page dimensions: truncate after rotation, then use
  // Kotlin's Float arithmetic for raster sizing. Drawing still fills the raster.
  guard let integerWidth = Int32(exactly: pageWidth.rounded(.towardZero)),
    let integerHeight = Int32(exactly: pageHeight.rounded(.towardZero)) else { return .Error("Unable to open this PDF.") }
  let scale = Float(targetLongEdgePx) / Float(max(1, max(integerWidth, integerHeight)))
  guard let width = Int(exactly: max(1, (Float(integerWidth) * scale).rounded())),
    let height = Int(exactly: max(1, (Float(integerHeight) * scale).rounded())) else { return .Error("Unable to open this PDF.") }
  try Task.checkCancellation()
  guard let space = CGColorSpace(name: CGColorSpace.sRGB),
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return .Error("Unable to open this PDF.") }
  let destination = CGRect(x: 0, y: 0, width: width, height: height)
  context.setFillColor(CGColor(gray: 1, alpha: 1)); context.fill(destination)
  // getDrawingTransform only scales DOWN. Apply pixel scaling explicitly before the
  // natural-size rotation/translation, otherwise small PDFs remain tiny in a large bitmap.
  context.scaleBy(x: CGFloat(width) / pageWidth, y: CGFloat(height) / pageHeight)
  context.concatenate(ref.getDrawingTransform(.cropBox, rect: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight), rotate: 0, preserveAspectRatio: true))
  try Task.checkCancellation()
  context.drawPDFPage(ref)
  try Task.checkCancellation()
  guard let image = context.makeImage() else { return .Error("Unable to open this PDF.") }
  return .Ready(.init(bitmap: image, pageIndex: index))
}
public func initialPdfPageIndex(savedProgress: ReaderProgressSnapshot?, pageCount: Int, openMode: ReaderOpenMode) -> Int {
  guard openMode != .StartFromBeginning, let savedProgress, savedProgress.locatorType == .PAGE,
        !savedProgress.isFinished, let page = savedProgress.page else { return 0 }
  return clamped(page, 0, max(0, pageCount - 1))
}
public func shouldPersistPdfProgress(pageCount: Int, initialRestoreCompleted: Bool, userNavigated: Bool) -> Bool {
  pageCount > 0 && initialRestoreCompleted && userNavigated
}
extension ReaderSessionStore {
  public func savePdfProgress(item: ReadableItem, pageIndex: Int, pageCount: Int, isFinished: Bool = false) {
    let count = max(0, pageCount), page = clamped(pageIndex, 0, max(0, count - 1))
    saveProgress(item: item, locator: .init(locatorType: .PAGE, page: page, percent: count > 0 ? Double(page + 1) / Double(count) : nil),
      isFinished: isFinished, syncState: item.sourceType == .LOCAL ? .CLEAN : .DIRTY, pageCount: count)
  }
}
func pdfProgressLabel(currentPageIndex: Int, pageCount: Int) -> String {
  pageCount > 0 ? "Page \(currentPageIndex + 1) of \(pageCount)" : "Preparing PDF"
}
func pdfOpenStatus(info: PdfDocumentInfoState, document: ReaderDocumentState, page: PdfPageRenderState,
                   firstPageShown: Bool, item: ReadableItem) -> ReaderOpenStatus {
  if case .Error(let failure) = info { return .Failed(failure) }
  if firstPageShown { return .Open }
  if case .Error = page { return .Failed(.PdfUnreadable) }
  return .Opening(document.openingStep(item: item))
}
