import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicsReaderInteractionTest {
  @Test("spread builder keeps cover as single page and pairs later pages for ltr") func test0()
    throws
  {

    let pages = samplePages(count: 5)

    let spreads = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [:])

    assertEquals([0], spreads[0].pageIndexes)
    assertEquals([1, 2], spreads[1].pageIndexes)
    assertEquals([3, 4], spreads[2].pageIndexes)
    assertEquals(1, spreads[1].resumePageIndex)
    assertEquals("2-3 / 5", spreads[1].progressLabel)

  }
  @Test("spread builder reverses display order for rtl but keeps resume page stable") func test1()
    throws
  {

    let pages = samplePages(count: 4)

    let spreads = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.rtl, useDoublePageSpreads: true,
      pageMetadataById: [:])

    assertEquals([2, 1], spreads[1].pageIndexes)
    assertEquals(1, spreads[1].resumePageIndex)
    assertEquals(1, spreads.indexOfPage(pageIndex: 1))
    assertEquals(1, spreads.indexOfPage(pageIndex: 2))

  }
  @Test("spread builder isolates wide pages without forcing following normal page solo")
  func test2() throws {

    let pages = samplePages(count: 6)

    let spreads = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [pages[1].id: ComicPageMetadata(width: 2400, height: 1200)])

    assertEquals([0], spreads[0].pageIndexes)
    assertEquals([1], spreads[1].pageIndexes)
    assertEquals([2, 3], spreads[2].pageIndexes)
    assertEquals([4, 5], spreads[3].pageIndexes)

  }
  @Test("spread builder isolates normal page before wide page") func test3() throws {

    let pages = samplePages(count: 6)

    let spreads = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [pages[2].id: ComicPageMetadata(width: 2400, height: 1200)])

    assertEquals([0], spreads[0].pageIndexes)
    assertEquals([1], spreads[1].pageIndexes)
    assertEquals([2], spreads[2].pageIndexes)
    assertEquals([3, 4], spreads[3].pageIndexes)
    assertEquals([5], spreads[4].pageIndexes)

  }
  @Test("single page mode keeps wide pages as one page") func test4() throws {

    let pages = samplePages(count: 2)

    let spreads = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.rtl, useDoublePageSpreads: false,
      pageMetadataById: [pages[0].id: ComicPageMetadata(width: 2400, height: 1200)])

    assertEquals([0], spreads[0].pageIndexes)
    assertEquals("spread-0-full", spreads[0].id)
    assertEquals([1], spreads[1].pageIndexes)

  }
  @Test("preview width allows wide pages to stay visibly landscape") func test5() throws {

    let page = ComicSpreadPage(
      spec: samplePages(count: 1).first!, metadata: ComicPageMetadata(width: 2400, height: 1200))

    let width = previewPageWidth(spreadPage: page, result: nil, previewHeight: 176)

    assertEquals(352, width)

  }
  @Test("odd width split windows cover the full source image") func test6() throws {

    let leftWindow = ComicPageSegment.LeftHalf.sourceWindow(imageWidth: 5, imageHeight: 10)
    let rightWindow = ComicPageSegment.RightHalf.sourceWindow(imageWidth: 5, imageHeight: 10)

    assertEquals(0, leftWindow.offsetX)
    assertEquals(3, leftWindow.width)
    assertEquals(3, rightWindow.offsetX)
    assertEquals(2, rightWindow.width)
    assertEquals(5, leftWindow.width + rightWindow.width)

  }
  @Test("split last page only finishes on terminal half") func test7() throws {

    assertFalse(
      isComicProgressFinished(
        pageIndex: 4, pageCount: 5, segment: ComicPageSegment.LeftHalf,
        readingDirection: ComicReadingDirection.ltr))
    assertTrue(
      isComicProgressFinished(
        pageIndex: 4, pageCount: 5, segment: ComicPageSegment.RightHalf,
        readingDirection: ComicReadingDirection.ltr))
    assertFalse(
      isComicProgressFinished(
        pageIndex: 4, pageCount: 5, segment: ComicPageSegment.RightHalf,
        readingDirection: ComicReadingDirection.rtl))
    assertTrue(
      isComicProgressFinished(
        pageIndex: 4, pageCount: 5, segment: ComicPageSegment.LeftHalf,
        readingDirection: ComicReadingDirection.rtl))

  }
  @Test("settled final spread stores last visible page as completed progress") func test8() throws {

    let pages = samplePages(count: 5)
    let finalSpread = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [:]
    ).last!

    let settledPosition = finalSpread.settledReadingPosition(currentPage: 2, pageCount: pages.count)

    assertEquals(4, settledPosition.pageIndex)
    assertEquals(3, settledPosition.resumeAnchorPage)
    assertTrue(
      isComicProgressFinished(
        pageIndex: settledPosition.pageIndex, pageCount: pages.count,
        segment: settledPosition.segment, readingDirection: ComicReadingDirection.ltr))

  }
  @Test("settled middle spread keeps existing current page when it is visible") func test9() throws
  {

    let pages = samplePages(count: 6)
    let middleSpread = buildComicPageSpreads(
      pages: pages, readingDirection: ComicReadingDirection.ltr, useDoublePageSpreads: true,
      pageMetadataById: [:])[1]

    let settledPosition = middleSpread.settledReadingPosition(
      currentPage: 2, pageCount: pages.count)

    assertEquals(2, settledPosition.pageIndex)
    assertEquals(1, settledPosition.resumeAnchorPage)

  }
  @Test("terminal forward swipe resolves by reading direction") func test10() throws {

    assertTrue(
      isTerminalForwardSwipe(
        horizontalDrag: -24, verticalDrag: 2, readingDirection: ComicReadingDirection.ltr,
        minDistance: 8))
    assertFalse(
      isTerminalForwardSwipe(
        horizontalDrag: 24, verticalDrag: 2, readingDirection: ComicReadingDirection.ltr,
        minDistance: 8))
    assertTrue(
      isTerminalForwardSwipe(
        horizontalDrag: 24, verticalDrag: 2, readingDirection: ComicReadingDirection.rtl,
        minDistance: 8))

  }
  @Test("terminal forward swipe ignores short or mostly vertical drags") func test11() throws {

    assertFalse(
      isTerminalForwardSwipe(
        horizontalDrag: -4, verticalDrag: 0, readingDirection: ComicReadingDirection.ltr,
        minDistance: 8))
    assertFalse(
      isTerminalForwardSwipe(
        horizontalDrag: -24, verticalDrag: 32, readingDirection: ComicReadingDirection.ltr,
        minDistance: 8))

  }
  @Test("terminal swipe ends the book only for a released single-finger swipe past the minimum")
  func test12() throws {

    func swipe(_ moves: (Int, ReaderOffset)...) -> Bool {
      let gesture = ComicTerminalSwipeGesture(
        readingDirection: ComicReadingDirection.ltr, minDistance: 72)
      moves.forEach { pointers, drag in
        gesture.onPointerEvent(pressedPointerCount: pointers, drag: drag)
      }
      return gesture.isForwardSwipeOnRelease()
    }

    assertTrue(swipe((1, ReaderOffset(x: -50, y: 0)), (1, ReaderOffset(x: -40, y: 2))))

    assertFalse(swipe((1, ReaderOffset(x: -30, y: 0))))

    assertFalse(
      swipe(
        (1, ReaderOffset(x: -100, y: 0)), (2, ReaderOffset(x: -20, y: 0)), (1, ReaderOffset.zero)))

    assertFalse(swipe((1, ReaderOffset(x: -100, y: 0)), (1, ReaderOffset(x: 80, y: 0))))

  }
  @Test("webtoon position stays on the page at the top until the strip reaches its end")
  func test13() throws {

    let midStrip = continuousReaderVisiblePosition(
      visiblePages: [
        ContinuousVisiblePage(index: 8, offset: -300, size: 1200),
        ContinuousVisiblePage(index: 9, offset: 900, size: 1200),
      ], pageCount: 10, isScrolledToEnd: false)
    assertEquals(8, midStrip?.pageIndex)
    assertEquals(0.25, midStrip?.offsetRatio ?? -1, 0.001)
    assertFalse(midStrip!.isFinishedInWebtoonMode(pageCount: 10))

    let tallLastPageAtTop = continuousReaderVisiblePosition(
      visiblePages: [ContinuousVisiblePage(index: 9, offset: -1000, size: 5000)], pageCount: 10,
      isScrolledToEnd: false)
    assertEquals(9, tallLastPageAtTop?.pageIndex)
    assertFalse(tallLastPageAtTop!.isFinishedInWebtoonMode(pageCount: 10))

    let shortLastPageAtEnd = continuousReaderVisiblePosition(
      visiblePages: [
        ContinuousVisiblePage(index: 8, offset: -100, size: 1200),
        ContinuousVisiblePage(index: 9, offset: 1100, size: 400),
      ], pageCount: 10, isScrolledToEnd: true)
    assertEquals(ContinuousVisiblePosition(pageIndex: 9, offsetRatio: 1), shortLastPageAtEnd)
    assertTrue(shortLastPageAtEnd!.isFinishedInWebtoonMode(pageCount: 10))
    assertNull(
      continuousReaderVisiblePosition(visiblePages: [], pageCount: 10, isScrolledToEnd: true))

  }
  @Test("webtoon positions are reported only when a scroll produced them") func test14() throws {

    let reporter = ContinuousPositionReporter()
    let restored = ContinuousVisiblePosition(pageIndex: 9, offsetRatio: 1)
    let drifted = ContinuousVisiblePosition(pageIndex: 8, offsetRatio: 0.9)

    assertNull(reporter.onFrame(isScrolling: false, position: restored))
    assertNull(reporter.onFrame(isScrolling: false, position: drifted))

    let scrolling = ContinuousVisiblePosition(pageIndex: 8, offsetRatio: 0.5)
    assertEquals(scrolling, reporter.onFrame(isScrolling: true, position: scrolling))
    assertNull(
      reporter.onFrame(isScrolling: true, position: scrolling.copy { $0.offsetRatio = 0.51 }))
    assertEquals(restored, reporter.onFrame(isScrolling: false, position: restored))

    assertNull(reporter.onFrame(isScrolling: false, position: drifted))

  }
  @Test("auto spread mode prefers large or landscape layouts") func test15() throws {

    assertTrue(
      shouldUseDoublePageSpreads(
        spreadMode: ComicSpreadMode.Auto, maxWidthDp: 900, maxHeightDp: 1200, pageCount: 10))
    assertTrue(
      shouldUseDoublePageSpreads(
        spreadMode: ComicSpreadMode.Auto, maxWidthDp: 800, maxHeightDp: 600, pageCount: 10))
    assertFalse(
      shouldUseDoublePageSpreads(
        spreadMode: ComicSpreadMode.Auto, maxWidthDp: 500, maxHeightDp: 900, pageCount: 10))

  }
  @Test("double page committed metadata indexing only requires current spread prefix") func test16()
    throws
  {

    assertEquals(
      [4, 5, 6, 7],
      requiredMetadataIndexes(currentPage: 6, pageCount: 10, useDoublePageSpreads: true))

  }
  @Test("double page background metadata indexing keeps warm lookahead prefix") func test17() throws
  {

    assertEquals(
      [4, 5, 6, 7, 8, 9],
      backgroundMetadataIndexes(currentPage: 6, pageCount: 10, useDoublePageSpreads: true))

  }
  @Test("single page committed metadata indexing stays local when split wide pages disabled")
  func test18() throws {

    assertEquals(
      [4], requiredMetadataIndexes(currentPage: 4, pageCount: 8, useDoublePageSpreads: false))

  }
  @Test("single page background metadata indexing stays local to reading window") func test19()
    throws
  {

    assertEquals(
      [4, 5, 3, 6, 2],
      backgroundMetadataIndexes(currentPage: 4, pageCount: 8, useDoublePageSpreads: false))

  }
  @Test("legacy split resume segment is sanitized away") func test20() throws {

    let state = ComicsReaderState(
      initialPage: 0, pageCount: 5, initialReaderMode: ComicReaderMode.paged,
      initialReadingDirection: ComicReadingDirection.ltr,
      initialPageFitMode: ComicPageFitMode.FitPage, initialSpreadMode: ComicSpreadMode.Single,
      initialSplitWidePages: false, initialResumeAnchorPage: 4,
      initialResumeSegment: ComicPageSegment.LeftHalf, initialResumeScrollOffsetRatio: nil)

    assertEquals(nil, state.resumeSegment)
    assertFalse(state.restoreResumeSegmentIfUnchanged(segment: ComicPageSegment.RightHalf))
    assertEquals(nil, state.resumeSegment)

  }
  @Test("tap action uses edge zones for ltr reading") func test21() throws {

    assertEquals(
      ReaderTapAction.Previous,
      resolveReaderTapAction(
        tapX: 10, containerWidth: 100, maxZoneWidth: 1000,
        readingDirection: ComicReadingDirection.ltr, isZoomed: false))
    assertEquals(
      ReaderTapAction.ToggleOverlay,
      resolveReaderTapAction(
        tapX: 50, containerWidth: 100, maxZoneWidth: 1000,
        readingDirection: ComicReadingDirection.ltr, isZoomed: false))
    assertEquals(
      ReaderTapAction.Next,
      resolveReaderTapAction(
        tapX: 95, containerWidth: 100, maxZoneWidth: 1000,
        readingDirection: ComicReadingDirection.ltr, isZoomed: false))

  }
  @Test("tap action mirrors edge zones for rtl reading") func test22() throws {

    assertEquals(
      ReaderTapAction.Next,
      resolveReaderTapAction(
        tapX: 10, containerWidth: 100, maxZoneWidth: 1000,
        readingDirection: ComicReadingDirection.rtl, isZoomed: false))
    assertEquals(
      ReaderTapAction.Previous,
      resolveReaderTapAction(
        tapX: 95, containerWidth: 100, maxZoneWidth: 1000,
        readingDirection: ComicReadingDirection.rtl, isZoomed: false))

  }
  @Test("tap action falls back to overlay when zoomed or width is invalid") func test23() throws {

    assertEquals(
      ReaderTapAction.ToggleOverlay,
      resolveReaderTapAction(
        tapX: 5, containerWidth: 100, maxZoneWidth: 1000,
        readingDirection: ComicReadingDirection.ltr, isZoomed: true))
    assertEquals(
      ReaderTapAction.ToggleOverlay,
      resolveReaderTapAction(
        tapX: 5, containerWidth: 0, maxZoneWidth: 1000, readingDirection: ComicReadingDirection.ltr,
        isZoomed: false))

  }
}
