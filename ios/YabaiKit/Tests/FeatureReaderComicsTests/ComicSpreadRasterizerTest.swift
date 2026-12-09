import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicSpreadRasterizerTest {
  @Test("layout uses segment crop window for fit page sizing") func test0() throws {

    let page = ComicSpreadPage(
      spec: sampleRasterPage(0), segment: ComicPageSegment.RightHalf,
      metadata: ComicPageMetadata(width: 101, height: 200))

    let layout = try ComicSpreadRasterizer.layout(
      spread: sampleRasterSpread(page),
      imageSizesByPageId: [page.spec.id: ReaderIntSize(width: 101, height: 200)],
      canvasSize: ReaderIntSize(width: 300, height: 300), pageFitMode: ComicPageFitMode.FitPage)

    let placement = try kotlinSingle(layout.pages)
    assertEquals(ComicPageSourceWindow(offsetX: 51, width: 50, height: 200), placement.sourceWindow)
    assertEquals(
      ComicRasterRect(left: 113, top: 0, width: 75, height: 300), placement.destinationBounds)

  }
  @Test("layout keeps fit width overflow centered inside page bounds") func test1() throws {

    let page = ComicSpreadPage(
      spec: sampleRasterPage(0), metadata: ComicPageMetadata(width: 100, height: 200))

    let layout = try ComicSpreadRasterizer.layout(
      spread: sampleRasterSpread(page),
      imageSizesByPageId: [page.spec.id: ReaderIntSize(width: 100, height: 200)],
      canvasSize: ReaderIntSize(width: 300, height: 300), pageFitMode: ComicPageFitMode.FitWidth)

    let placement = try kotlinSingle(layout.pages)
    assertEquals(ComicRasterRect(left: 0, top: 0, width: 300, height: 300), placement.pageBounds)
    assertEquals(
      ComicRasterRect(left: 0, top: -150, width: 300, height: 600), placement.destinationBounds)

  }
  @Test("layout uses fit height sizing inside page bounds") func test2() throws {

    let page = ComicSpreadPage(
      spec: sampleRasterPage(0), metadata: ComicPageMetadata(width: 100, height: 200))

    let layout = try ComicSpreadRasterizer.layout(
      spread: sampleRasterSpread(page),
      imageSizesByPageId: [page.spec.id: ReaderIntSize(width: 100, height: 200)],
      canvasSize: ReaderIntSize(width: 300, height: 300), pageFitMode: ComicPageFitMode.FitHeight)

    let placement = try kotlinSingle(layout.pages)
    assertEquals(ComicRasterRect(left: 0, top: 0, width: 300, height: 300), placement.pageBounds)
    assertEquals(
      ComicRasterRect(left: 75, top: 0, width: 150, height: 300), placement.destinationBounds)

  }
  @Test("fit page double spread preserves rtl page order and centered spread bounds") func test3()
    throws
  {

    let pages = sampleRasterPages(count: 4)
    let spread = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.rtl, useDoublePageSpreads: true,
      pageMetadataById: [:])[1]

    let layout = try ComicSpreadRasterizer.layout(
      spread: spread,
      imageSizesByPageId: [
        pages[1].id: ReaderIntSize(width: 100, height: 200),
        pages[2].id: ReaderIntSize(width: 100, height: 200),
      ], canvasSize: ReaderIntSize(width: 500, height: 300), pageFitMode: ComicPageFitMode.FitPage)

    assertEquals([2, 1], layout.pages.map { $0.page.pageIndex })
    assertEquals(
      ComicRasterRect(left: 100, top: 0, width: 150, height: 300), layout.pages[0].pageBounds)
    assertEquals(
      ComicRasterRect(left: 250, top: 0, width: 150, height: 300), layout.pages[1].pageBounds)
    assertEquals(
      ComicRasterRect(left: 100, top: 0, width: 150, height: 300), layout.pages[0].destinationBounds
    )
    assertEquals(
      ComicRasterRect(left: 250, top: 0, width: 150, height: 300), layout.pages[1].destinationBounds
    )

  }
  @Test("layout applies stitched spread overlap to the second page") func test4() throws {

    let pages = sampleRasterPages(count: 3)
    let spread = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [:])[1]

    let layout = try ComicSpreadRasterizer.layout(
      spread: spread,
      imageSizesByPageId: [
        pages[1].id: ReaderIntSize(width: 100, height: 200),
        pages[2].id: ReaderIntSize(width: 100, height: 200),
      ], canvasSize: ReaderIntSize(width: 400, height: 200), pageFitMode: ComicPageFitMode.FitPage,
      stitchedSpreadOverlapPx: 1)

    assertEquals(
      ComicRasterRect(left: 100, top: 0, width: 100, height: 200), layout.pages[0].pageBounds)
    assertEquals(
      ComicRasterRect(left: 199, top: 0, width: 100, height: 200), layout.pages[1].pageBounds)
    assertEquals(
      ComicRasterRect(left: 199, top: 0, width: 100, height: 200), layout.pages[1].clipBounds)

  }
  @Test("rasterize returns an image bitmap at the requested canvas size") func test5() throws {

    let page = ComicSpreadPage(spec: sampleRasterPage(0), segment: ComicPageSegment.RightHalf)
    let source = try solidBitmap(
      width: 40, height: 10, color: ReaderColor(red: 0, green: 1, blue: 0))

    let rendered = try ComicSpreadRasterizer.rasterize(
      spread: sampleRasterSpread(page), pageImagesById: [page.spec.id: ComicImage(source)],
      canvasSize: ReaderIntSize(width: 20, height: 10), pageFitMode: ComicPageFitMode.FitPage,
      backgroundColor: TestCanvasColor)

    assertEquals(20, rendered.width)
    assertEquals(10, rendered.height)

  }
  @Test("rasterize keeps reader background around centered fit spread") func test6() throws {

    let pages = sampleRasterPages(count: 3)
    let spread = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [:])[1]
    let pageImage = try solidBitmap(
      width: 100, height: 200, color: ReaderColor(red: 0, green: 0, blue: 1))

    let rendered = try ComicSpreadRasterizer.rasterize(
      spread: spread,
      pageImagesById: [pages[1].id: ComicImage(pageImage), pages[2].id: ComicImage(pageImage)],
      canvasSize: ReaderIntSize(width: 500, height: 300), pageFitMode: ComicPageFitMode.FitPage,
      backgroundColor: TestCanvasColor)

    assertEquals(500, rendered.width)
    assertEquals(300, rendered.height)
    assertEquals([UInt8(10), 13, 17, 255], try pixel(rendered, 0, 0))

  }
}
