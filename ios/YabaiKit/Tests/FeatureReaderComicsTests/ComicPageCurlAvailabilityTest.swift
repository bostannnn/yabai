import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPageCurlAvailabilityTest {
  @Test("curl pager layer keeps slide path on unsupported api or slide style") func test0() throws {

    assertFalse(
      shouldUseComicPageCurlPagerLayer(pageTurnStyle: PageTurnStyle.Slide, shaderSupported: true))
    assertFalse(
      shouldUseComicPageCurlPagerLayer(
        pageTurnStyle: PageTurnStyle.Curl, readerMode: ComicReaderMode.verticalScroll,
        shaderSupported: true))
    assertFalse(
      shouldUseComicPageCurlPagerLayer(pageTurnStyle: PageTurnStyle.Curl, shaderSupported: false))
    assertTrue(
      shouldUseComicPageCurlPagerLayer(pageTurnStyle: PageTurnStyle.Curl, shaderSupported: true))

  }
  @Test("curl availability requires curl style paged mode api 33 unzoomed and composites")
  func test1() throws {

    let available = resolveComicPageCurlAvailability(
      pageTurnStyle: PageTurnStyle.Curl, readerMode: ComicReaderMode.paged, shaderSupported: true,
      isCurrentPageZoomed: false, hasCurrentComposite: true, hasAdjacentComposite: true,
      containerSize: ReaderIntSize(width: 400, height: 600))

    assertTrue(available.isAvailable)
    assertNull(available.reason)

  }
  @Test(
    "curl availability falls back for unsupported api slide style scroll mode or missing composites"
  ) func test2() throws {

    assertEquals(
      ComicPageCurlUnavailableReason.UnsupportedApi,
      resolveComicPageCurlAvailability(
        pageTurnStyle: PageTurnStyle.Curl, readerMode: ComicReaderMode.paged,
        shaderSupported: false, isCurrentPageZoomed: false, hasCurrentComposite: true,
        hasAdjacentComposite: true
      ).reason)
    assertEquals(
      ComicPageCurlUnavailableReason.PageTurnStyleNotCurl,
      resolveComicPageCurlAvailability(
        pageTurnStyle: PageTurnStyle.Slide, readerMode: ComicReaderMode.paged,
        shaderSupported: true, isCurrentPageZoomed: false, hasCurrentComposite: true,
        hasAdjacentComposite: true
      ).reason)
    assertEquals(
      ComicPageCurlUnavailableReason.ReaderModeNotPaged,
      resolveComicPageCurlAvailability(
        pageTurnStyle: PageTurnStyle.Curl, readerMode: ComicReaderMode.verticalScroll,
        shaderSupported: true, isCurrentPageZoomed: false, hasCurrentComposite: true,
        hasAdjacentComposite: true
      ).reason)
    assertEquals(
      ComicPageCurlUnavailableReason.MissingAdjacentComposite,
      resolveComicPageCurlAvailability(
        pageTurnStyle: PageTurnStyle.Curl, readerMode: ComicReaderMode.paged, shaderSupported: true,
        isCurrentPageZoomed: false, hasCurrentComposite: true, hasAdjacentComposite: false
      ).reason)

  }
  @Test("curl availability is disabled while current page is zoomed") func test3() throws {

    let availability = resolveComicPageCurlAvailability(
      pageTurnStyle: PageTurnStyle.Curl, readerMode: ComicReaderMode.paged, shaderSupported: true,
      isCurrentPageZoomed: true, hasCurrentComposite: true, hasAdjacentComposite: true)

    assertFalse(availability.isAvailable)
    assertEquals(ComicPageCurlUnavailableReason.Zoomed, availability.reason)

  }
  @Test("target spread selection keeps reading order for ltr and rtl drags") func test4() throws {

    assertEquals(
      2,
      resolveComicPageCurlTargetSpreadIndex(
        horizontalDrag: -32, readingDirection: ComicReadingDirection.ltr, touchSlop: 8,
        currentSpreadIndex: 1, spreadCount: 4))
    assertEquals(
      2,
      resolveComicPageCurlTargetSpreadIndex(
        horizontalDrag: 32, readingDirection: ComicReadingDirection.rtl, touchSlop: 8,
        currentSpreadIndex: 1, spreadCount: 4))
    assertEquals(
      0,
      resolveComicPageCurlTargetSpreadIndex(
        horizontalDrag: 32, readingDirection: ComicReadingDirection.ltr, touchSlop: 8,
        currentSpreadIndex: 1, spreadCount: 4))
    assertNull(
      resolveComicPageCurlTargetSpreadIndex(
        horizontalDrag: -32, readingDirection: ComicReadingDirection.rtl, touchSlop: 8,
        currentSpreadIndex: 0, spreadCount: 4))

  }
}
