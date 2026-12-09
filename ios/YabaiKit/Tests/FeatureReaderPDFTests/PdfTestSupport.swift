import CoreGraphics
import CoreModel
import FeatureReaderCore
import Foundation
import PDFKit
import Synchronization
import Testing
@testable import FeatureReaderPDF

func pdfItem(_ source: SourceType = .LOCAL) -> ReadableItem {
  .init(id: "pdf:1", sourceType: source, libraryId: "library:1", title: "PDF Test", format: .PDF)
}
func pdfImage(width: Int = 595, height: Int = 842) throws -> CGImage {
  let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
    bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
  context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
  context.fill(CGRect(x: 0, y: 0, width: width, height: height))
  return try #require(context.makeImage())
}
func pdfFixture(locked: Bool = false) throws -> URL {
  let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
  var box = CGRect(x: 0, y: 0, width: 200, height: 300)
  let metadata: CFDictionary? = locked ? [kCGPDFContextOwnerPassword as String: "owner", kCGPDFContextUserPassword as String: "reader"] as CFDictionary : nil
  let context = try #require(CGContext(url as CFURL, mediaBox: &box, metadata))
  let rgb = try #require(CGColorSpace(name: CGColorSpace.sRGB))
  for (width, height, color) in [(200.0, 300.0, CGColor(red: 1, green: 0, blue: 0, alpha: 1)),
                                 (400.0, 200.0, CGColor(red: 0, green: 1, blue: 0, alpha: 1)),
                                 (200.0, 300.0, CGColor(red: 0, green: 0, blue: 1, alpha: 1))] {
    var pageBox = CGRect(x: 0, y: 0, width: width, height: height)
    let data = withUnsafeBytes(of: &pageBox) { Data($0) }
    context.beginPDFPage([kCGPDFContextMediaBox as String: data] as CFDictionary)
    context.setFillColor(try #require(CGColor(colorSpace: rgb, components: color.components ?? []))); context.fill(pageBox)
    // Distinct corner proves rotation direction as well as output dimensions.
    context.setFillColor(try #require(CGColor(colorSpace: rgb, components: [1, 1, 0, 1])))
    context.fill(CGRect(x: 0, y: 0, width: 40, height: 40))
    context.endPDFPage()
  }
  context.closePDF()
  if !locked {
    let document = try #require(PDFDocument(url: url))
    try #require(document.page(at: 2)).rotation = 90
    #expect(document.write(to: url))
  }
  return url
}
func pdfPixel(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
  var bytes = [UInt8](repeating: 0, count: 4)
  try bytes.withUnsafeMutableBytes { data in
    let context = try #require(CGContext(data: data.baseAddress, width: 1, height: 1,
      bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
    context.translateBy(x: CGFloat(-x), y: CGFloat(-y))
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
  }
  return bytes
}
final class PdfStore: ReaderSessionStore {
  let isHydratedFlow: CurrentValueFlow<Bool>
  let progressByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>>([:])
  let sessionByItemIdFlow = CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>>([:])
  let writes = Mutex<[ReaderProgressSnapshot]>([])
  let pageCounts = Mutex<[Int?]>([])
  let flushes = Mutex(0)
  init(hydrated: Bool = true, saved: ReaderProgressSnapshot? = nil) {
    isHydratedFlow = CurrentValueFlow(hydrated)
    if let saved { progressByItemIdFlow.set([saved.itemId: saved]) }
  }
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? { progressByItemIdFlow.value[item.id] }
  func saveProgress(item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64) {
    let progress = ReaderProgressSnapshot(itemId: item.id, locatorType: locator.locatorType, page: locator.page,
      percent: locator.percent, isFinished: isFinished, syncState: syncState, updatedAtEpochMillis: updatedAtEpochMillis)
    writes.withLock { $0.append(progress) }
    pageCounts.withLock { $0.append(pageCount) }
    progressByItemIdFlow.set([item.id: progress])
  }
  func requestFlushPendingWrites() { flushes.withLock { $0 += 1 } }
  func replaceProgressIfCurrent(expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?) async throws -> Bool { false }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? { nil }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {}
  func clearProgress(itemId: String) {}
  func clearItem(itemId: String) {}
  func restoreItem(itemId: String) {}
}
final class PdfRecorder: JournalReadingSessionRecorder {
  let inputs = Mutex<[JournalReadingSessionInput]>([])
  func recordReadingSession(input: JournalReadingSessionInput) async throws { inputs.withLock { $0.append(input) } }
}
final class PdfFastClock: ReaderFrameClock {
  let time = Mutex<Int64>(0)
  func nextFrameNanos() async throws -> Int64 {
    try Task.checkCancellation(); await Task.yield()
    return time.withLock { $0 += 16_666_667; return $0 }
  }
}
@MainActor func pdfEventually(_ predicate: () -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !predicate() { if ContinuousClock.now > deadline { throw PdfTimeout() }; await Task.yield() }
}
struct PdfTimeout: Error {}
func pdfPointer(_ x: Float, _ y: Float = 100, pressed: Bool = true, time: Int64 = 0, id: Int = 1) -> ReaderPointerSample {
  .init(id: id, position: .init(x: x, y: y), pressed: pressed, timeMillis: time)
}
