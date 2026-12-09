import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPageCurlSheetGeometryTest {
  @Test("single page curl bounds exclude letterbox") func test0() throws {

    let page = sampleCurlGeometryPage(0)
    let layout = try ComicSpreadRasterizer.layout(
      spread: sampleCurlGeometrySpread(ComicSpreadPage(spec: page)),
      imageSizesByPageId: [page.id: ReaderIntSize(width: 100, height: 200)],
      canvasSize: ReaderIntSize(width: 300, height: 300), pageFitMode: ComicPageFitMode.FitPage)

    let sheet = resolveComicPageCurlSheetBounds(
      layout: layout, readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next)!

    assertEquals(ComicPageCurlSheetSide.Right, sheet.side)
    assertEquals(ComicRasterRect(left: 75, top: 0, width: 150, height: 300), sheet.bounds)

  }
  @Test("wide solo page curl bounds exclude vertical letterbox") func test1() throws {

    let page = sampleCurlGeometryPage(0)
    let layout = try ComicSpreadRasterizer.layout(
      spread: sampleCurlGeometrySpread(
        ComicSpreadPage(spec: page, metadata: ComicPageMetadata(width: 2400, height: 1200))),
      imageSizesByPageId: [page.id: ReaderIntSize(width: 2400, height: 1200)],
      canvasSize: ReaderIntSize(width: 400, height: 400), pageFitMode: ComicPageFitMode.FitPage)

    let sheet = resolveComicPageCurlSheetBounds(
      layout: layout, readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next)!

    assertEquals(ComicRasterRect(left: 0, top: 100, width: 400, height: 200), sheet.bounds)

  }
  @Test("split page curl bounds use visible segment bounds") func test2() throws {

    let page = sampleCurlGeometryPage(0)
    let layout = try ComicSpreadRasterizer.layout(
      spread: sampleCurlGeometrySpread(
        ComicSpreadPage(
          spec: page, segment: ComicPageSegment.RightHalf,
          metadata: ComicPageMetadata(width: 101, height: 200))),
      imageSizesByPageId: [page.id: ReaderIntSize(width: 101, height: 200)],
      canvasSize: ReaderIntSize(width: 300, height: 300), pageFitMode: ComicPageFitMode.FitPage)

    let sheet = resolveComicPageCurlSheetBounds(
      layout: layout, readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next)!

    assertEquals(ComicRasterRect(left: 113, top: 0, width: 75, height: 300), sheet.bounds)

  }
  @Test("spread curl uses one page half instead of full spread") func test3() throws {

    let pages = sampleCurlGeometryPages(count: 3)
    let spread = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [:])[1]
    let layout = try ComicSpreadRasterizer.layout(
      spread: spread,
      imageSizesByPageId: [
        pages[1].id: ReaderIntSize(width: 100, height: 200),
        pages[2].id: ReaderIntSize(width: 100, height: 200),
      ], canvasSize: ReaderIntSize(width: 500, height: 300), pageFitMode: ComicPageFitMode.FitPage)

    let sheet = resolveComicPageCurlSheetBounds(
      layout: layout, readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next)!

    assertEquals(ComicPageCurlSheetSide.Right, sheet.side)
    assertEquals(ComicRasterRect(left: 250, top: 0, width: 150, height: 300), sheet.bounds)

  }
  @Test("spread turn hinges at the gutter and lands on the facing page") func test4() throws {

    let pages = sampleCurlGeometryPages(count: 5)
    let spreads = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [:])
    let current = try sampleCurlGeometryLayout(pages: spreads[1].pages)
    let next = try sampleCurlGeometryLayout(pages: spreads[2].pages)

    let forward = resolvePageCurlTurn(
      currentLayout: current, targetLayout: next, readingDirection: ComicReadingDirection.ltr,
      target: PageCurlTarget.Next)!
    let backward = resolvePageCurlTurn(
      currentLayout: current, targetLayout: next, readingDirection: ComicReadingDirection.ltr,
      target: PageCurlTarget.Previous)!

    assertEquals(
      ComicRasterRect(left: 250, top: 0, width: 150, height: 300).toIntRect(), forward.paperBounds)
    assertEquals(250, forward.sheet.hingeX, 0.0001)
    assertEquals(1, forward.sheet.outward, 0.0001)
    assertEquals(
      ComicRasterRect(left: 100, top: 0, width: 300, height: 300).toIntRect(), forward.bookBounds)
    assertTrue(forward.backIsFacingPage)
    assertEquals(PageCurlFollow.Edge, forward.follow)
    assertEquals(250, backward.sheet.hingeX, 0.0001)
    assertEquals(-1, backward.sheet.outward, 0.0001)
    assertEquals(PageCurlFollow.Edge, backward.follow)

  }
  @Test("single page turns hinge on the reading start edge and go back with the previous page")
  func test5() throws {

    let current = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(1)),
      canvasSize: ReaderIntSize(width: 300, height: 300))
    let adjacent = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(0)),
      canvasSize: ReaderIntSize(width: 300, height: 300))

    let forward = resolvePageCurlTurn(
      currentLayout: current, targetLayout: adjacent, readingDirection: ComicReadingDirection.ltr,
      target: PageCurlTarget.Next)!
    let backward = resolvePageCurlTurn(
      currentLayout: current, targetLayout: adjacent, readingDirection: ComicReadingDirection.ltr,
      target: PageCurlTarget.Previous)!
    let rtlForward = resolvePageCurlTurn(
      currentLayout: current, targetLayout: adjacent, readingDirection: ComicReadingDirection.rtl,
      target: PageCurlTarget.Next)!

    assertEquals(
      ComicRasterRect(left: 75, top: 0, width: 150, height: 300).toIntRect(), forward.paperBounds)
    assertEquals(forward.paperBounds, forward.bookBounds)
    assertEquals(75, forward.sheet.hingeX, 0.0001)
    assertEquals(PageCurlFollow.Edge, forward.follow)
    assertTrue(!forward.backIsFacingPage)
    assertEquals(PageCurlFollow.Fold, backward.follow)
    assertTrue(backward.sheetIsAdjacentPage)
    assertEquals(75, backward.sheet.hingeX, 0.0001)
    assertEquals(225, rtlForward.sheet.hingeX, 0.0001)
    assertEquals(-1, rtlForward.sheet.outward, 0.0001)

  }
  @Test("turning leaf may swing above and below a letterboxed page but not past its sides")
  func test6() throws {

    let current = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(1)),
      canvasSize: ReaderIntSize(width: 300, height: 700))
    let adjacent = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(2)),
      canvasSize: ReaderIntSize(width: 300, height: 700))

    let turn = resolvePageCurlTurn(
      currentLayout: current, targetLayout: adjacent, readingDirection: ComicReadingDirection.ltr,
      target: PageCurlTarget.Next)!

    assertEquals(
      ComicRasterRect(left: 0, top: 50, width: 300, height: 600).toIntRect(), turn.paperBounds)
    assertEquals(
      ComicRasterRect(left: 0, top: 0, width: 300, height: 700).toIntRect(), turn.bookBounds)

  }
  @Test("different layouts use a viewport curl") func test7() throws {

    let single = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(0)),
      canvasSize: ReaderIntSize(width: 300, height: 300))
    let spread = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(1)),
      ComicSpreadPage(spec: sampleCurlGeometryPage(2)),
      canvasSize: ReaderIntSize(width: 300, height: 300))

    assertEquals(
      ComicRasterRect(left: 0, top: 0, width: 300, height: 300).toIntRect(),
      resolvePageCurlTurn(
        currentLayout: single, targetLayout: spread, readingDirection: ComicReadingDirection.ltr,
        target: PageCurlTarget.Next)?.paperBounds)

  }
  @Test("transition policy allows compatible single and spread layouts") func test8() throws {

    let firstSingle = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(0)),
      canvasSize: ReaderIntSize(width: 300, height: 300))
    let nextSingle = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(1)),
      canvasSize: ReaderIntSize(width: 300, height: 300))
    let firstSpread = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(2)),
      ComicSpreadPage(spec: sampleCurlGeometryPage(3)))
    let nextSpread = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(4)),
      ComicSpreadPage(spec: sampleCurlGeometryPage(5)))

    assertEquals(
      ComicPageCurlTransitionPolicy.UseCurl,
      resolveComicPageCurlTransitionPolicy(
        currentLayout: firstSingle, targetLayout: nextSingle,
        readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next))
    assertEquals(
      ComicPageCurlTransitionPolicy.UseCurl,
      resolveComicPageCurlTransitionPolicy(
        currentLayout: firstSpread, targetLayout: nextSpread,
        readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next))

  }
  @Test("transition policy curls viewport when single and spread layouts differ") func test9()
    throws
  {

    let single = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(0)),
      canvasSize: ReaderIntSize(width: 300, height: 300))
    let spread = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: sampleCurlGeometryPage(1)),
      ComicSpreadPage(spec: sampleCurlGeometryPage(2)),
      canvasSize: ReaderIntSize(width: 300, height: 300))

    assertEquals(
      ComicPageCurlTransitionPolicy.UseViewportCurl,
      resolveComicPageCurlTransitionPolicy(
        currentLayout: single, targetLayout: spread, readingDirection: ComicReadingDirection.ltr,
        target: PageCurlTarget.Next))
    assertEquals(
      ComicPageCurlTransitionPolicy.UseViewportCurl,
      resolveComicPageCurlTransitionPolicy(
        currentLayout: spread, targetLayout: single, readingDirection: ComicReadingDirection.ltr,
        target: PageCurlTarget.Next))

  }
  @Test("transition policy curls viewport when page bounds differ") func test10() throws {

    let portraitPage = sampleCurlGeometryPage(0)
    let widePage = sampleCurlGeometryPage(1)
    let portraitLayout = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: portraitPage), canvasSize: ReaderIntSize(width: 300, height: 300),
      imageSizesByPageId: [portraitPage.id: ReaderIntSize(width: 100, height: 200)])
    let wideLayout = try sampleCurlGeometryLayout(
      ComicSpreadPage(spec: widePage, metadata: ComicPageMetadata(width: 2400, height: 1200)),
      canvasSize: ReaderIntSize(width: 300, height: 300),
      imageSizesByPageId: [widePage.id: ReaderIntSize(width: 2400, height: 1200)])

    assertEquals(
      ComicPageCurlTransitionPolicy.UseViewportCurl,
      resolveComicPageCurlTransitionPolicy(
        currentLayout: portraitLayout, targetLayout: wideLayout,
        readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next))

  }
  @Test("ltr and rtl outgoing page selection mirrors at the gutter") func test11() throws {

    assertEquals(
      ComicPageCurlSheetSide.Right,
      resolveComicPageCurlOutgoingSheetSide(
        readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next))
    assertEquals(
      ComicPageCurlSheetSide.Left,
      resolveComicPageCurlOutgoingSheetSide(
        readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Previous))
    assertEquals(
      ComicPageCurlSheetSide.Left,
      resolveComicPageCurlOutgoingSheetSide(
        readingDirection: ComicReadingDirection.rtl, target: PageCurlTarget.Next))
    assertEquals(
      ComicPageCurlSheetSide.Right,
      resolveComicPageCurlOutgoingSheetSide(
        readingDirection: ComicReadingDirection.rtl, target: PageCurlTarget.Previous))

  }
  @Test("first and last spread fallback uses adjacent targets and visible page bounds")
  func test12() throws {

    let page = sampleCurlGeometryPage(0)
    let layout = try ComicSpreadRasterizer.layout(
      spread: sampleCurlGeometrySpread(ComicSpreadPage(spec: page)),
      imageSizesByPageId: [page.id: ReaderIntSize(width: 100, height: 200)],
      canvasSize: ReaderIntSize(width: 300, height: 300), pageFitMode: ComicPageFitMode.FitPage)

    assertNull(
      resolveComicPageCurlTargetSpreadIndex(
        currentSpreadIndex: 0, spreadCount: 3, target: PageCurlTarget.Previous))
    assertEquals(
      1,
      resolveComicPageCurlTargetSpreadIndex(
        currentSpreadIndex: 0, spreadCount: 3, target: PageCurlTarget.Next))
    assertEquals(
      1,
      resolveComicPageCurlTargetSpreadIndex(
        currentSpreadIndex: 2, spreadCount: 3, target: PageCurlTarget.Previous))
    assertNull(
      resolveComicPageCurlTargetSpreadIndex(
        currentSpreadIndex: 2, spreadCount: 3, target: PageCurlTarget.Next))

    let firstForwardSheet = resolveComicPageCurlSheetBounds(
      layout: layout, readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Next)!
    let lastBackwardSheet = resolveComicPageCurlSheetBounds(
      layout: layout, readingDirection: ComicReadingDirection.ltr, target: PageCurlTarget.Previous)!

    assertEquals(ComicPageCurlSheetSide.Right, firstForwardSheet.side)
    assertEquals(ComicPageCurlSheetSide.Left, lastBackwardSheet.side)
    assertEquals(
      ComicRasterRect(left: 75, top: 0, width: 150, height: 300), firstForwardSheet.bounds)
    assertEquals(
      ComicRasterRect(left: 75, top: 0, width: 150, height: 300), lastBackwardSheet.bounds)

  }
}
