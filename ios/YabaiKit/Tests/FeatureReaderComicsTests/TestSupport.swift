import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import ImageIO
import Testing

@testable import FeatureReaderComics

func assertEquals<T: Equatable>(
  _ expected: T?, _ actual: T?, sourceLocation: SourceLocation = #_sourceLocation
) { #expect(expected == actual, sourceLocation: sourceLocation) }
func assertEquals(
  _ expected: Float, _ actual: Float, _ tolerance: Float,
  sourceLocation: SourceLocation = #_sourceLocation
) { #expect(abs(expected - actual) <= tolerance, sourceLocation: sourceLocation) }
func assertTrue(_ value: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(value, sourceLocation: sourceLocation)
}
func assertFalse(_ value: Bool, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(!value, sourceLocation: sourceLocation)
}
func assertNull<T>(_ value: T?, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(value == nil, sourceLocation: sourceLocation)
}
func assertNotNull<T>(_ value: T?, sourceLocation: SourceLocation = #_sourceLocation) {
  #expect(value != nil, sourceLocation: sourceLocation)
}
func assertNotEquals<T: Equatable>(
  _ a: T, _ b: T, sourceLocation: SourceLocation = #_sourceLocation
) { #expect(a != b, sourceLocation: sourceLocation) }
extension Array where Element: Hashable { func asSet() -> Set<Element> { Set(self) } }
func samplePages(count: Int) -> [ComicPageSpec] {
  (0..<count).map { .init(id: "page-\($0)", pageIndex: $0, contentDescription: "Page \($0+1)") }
}
func samplePreparationPages(count: Int) -> [ComicPageSpec] { samplePages(count: count) }
func sampleRasterPages(count: Int) -> [ComicPageSpec] { samplePages(count: count) }
func sampleCurlGeometryPages(count: Int) -> [ComicPageSpec] { samplePages(count: count) }
func sampleRasterPage(_ index: Int) -> ComicPageSpec {
  .init(id: "page-\(index)", pageIndex: index, contentDescription: "Page \(index+1)")
}
func sampleCurlGeometryPage(_ index: Int) -> ComicPageSpec { sampleRasterPage(index) }
func sampleRasterSpread(_ pages: ComicSpreadPage...) -> ComicPageSpread { sampleSpread(pages) }
func sampleCurlGeometrySpread(_ pages: ComicSpreadPage...) -> ComicPageSpread {
  sampleSpread(pages)
}
func sampleSpread(_ pages: [ComicSpreadPage]) -> ComicPageSpread {
  .init(
    id: "spread-" + pages.map(\.spec.id).joined(separator: "-"), pages: pages,
    pageIndexes: pages.map(\.pageIndex), resumePageIndex: pages.first!.pageIndex,
    progressLabel: pages.map { String($0.pageIndex + 1) }.joined(separator: ", "))
}
func sampleCurlGeometryLayout(
  _ pages: ComicSpreadPage..., canvasSize: ReaderIntSize = .init(width: 500, height: 300),
  imageSizesByPageId: ModelStringMap<ReaderIntSize>? = nil
) throws -> ComicSpreadRasterLayout {
  try sampleCurlGeometryLayout(
    pages: pages, canvasSize: canvasSize, imageSizesByPageId: imageSizesByPageId)
}
func sampleCurlGeometryLayout(
  pages: [ComicSpreadPage], canvasSize: ReaderIntSize = .init(width: 500, height: 300),
  imageSizesByPageId: ModelStringMap<ReaderIntSize>? = nil
) throws -> ComicSpreadRasterLayout {
  try ComicSpreadRasterizer.layout(
    spread: sampleSpread(pages),
    imageSizesByPageId: imageSizesByPageId
      ?? ModelStringMap(pages.map { ($0.spec.id, ReaderIntSize(width: 100, height: 200)) }),
    canvasSize: canvasSize, pageFitMode: .FitPage)
}
func displayTitleItem(title: String, comicMetadata: ComicMetadata?) -> ReadableItem {
  .init(
    id: "local:item:comic", sourceType: .LOCAL, libraryId: "local:library", title: title,
    format: .CBZ, comicMetadata: comicMetadata)
}
@MainActor func viewportState() throws -> ComicPageViewportState {
  try .init(initialScale: 1, initialOffsetX: 0, initialOffsetY: 0)
}
extension ComicPageViewportState {
  func contentPointAt(_ point: ReaderOffset, _ size: ReaderIntSize) -> ReaderOffset {
    let d = point - size.center - offset
    return .init(x: d.x / scale, y: d.y / scale)
  }
}
func assertOffsetEquals(_ expected: ReaderOffset, _ actual: ReaderOffset) {
  assertEquals(expected.x, actual.x, 0.001)
  assertEquals(expected.y, actual.y, 0.001)
}
func assertNumbers(expected: [ReaderPageNumber], actual: [ReaderPageNumber]) {
  assertEquals(expected.map(\.label), actual.map(\.label))
  for (e, a) in zip(expected, actual) { assertEquals(e.centerFraction, a.centerFraction, 0.002) }
}
extension ContinuousVisiblePosition {
  func isFinishedInWebtoonMode(pageCount: Int) -> Bool {
    isComicProgressFinished(
      pageIndex: pageIndex, pageCount: pageCount, segment: nil, readingDirection: .ltr,
      readerMode: .verticalScroll, scrollOffsetRatio: offsetRatio)
  }
}
let TestCanvasColor = ReaderColor(red: 10 / 255, green: 13 / 255, blue: 17 / 255)
func solidBitmap(width: Int, height: Int, color: ReaderColor) throws -> CGImage {
  let context = try #require(comicBitmapContext(width: width, height: height))
  let space = try #require(context.colorSpace)
  context.setFillColor(
    try #require(
      CGColor(
        colorSpace: space,
        components: [
          CGFloat(color.red), CGFloat(color.green), CGFloat(color.blue), CGFloat(color.alpha),
        ])))
  context.fill(CGRect(x: 0, y: 0, width: width, height: height))
  return try #require(context.makeImage())
}
func encodedBitmap(width: Int, height: Int) throws -> Data {
  try encodeImage(
    solidBitmap(width: width, height: height, color: .init(red: 0, green: 0, blue: 0)))
}
func encodeImage(_ image: CGImage, type: String = "public.png", properties: [CFString: Any] = [:])
  throws -> Data
{
  let data = NSMutableData()
  let destination = try #require(CGImageDestinationCreateWithData(data, type as CFString, 1, nil))
  CGImageDestinationAddImage(destination, image, properties as CFDictionary)
  #expect(CGImageDestinationFinalize(destination))
  return data as Data
}
func pixel(_ image: CGImage, _ x: Int, _ y: Int) throws -> [UInt8] {
  let pixels = try #require(comicPixels(image))
  let i = (y * image.width + x) * 4
  return Array(pixels[i..<i + 4])
}
