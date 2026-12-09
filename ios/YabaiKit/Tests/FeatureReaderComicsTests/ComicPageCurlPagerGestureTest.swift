import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPageCurlPagerGestureTest {
  @Test("valid adjacent target starts curl throughout reader surface") func test0() throws {

    assertEquals(
      ComicPageCurlGestureStartPolicy.StartCurl,
      resolveComicPageCurlGestureStartPolicy(
        targetSpreadIndex: 2, hasCurrentComposite: true, hasUnderneathComposite: true,
        sheetBounds: ReaderIntRect(left: 100, top: 0, right: 300, bottom: 300)))

  }
  @Test("valid adjacent target inside sheet starts curl") func test1() throws {

    assertEquals(
      ComicPageCurlGestureStartPolicy.StartCurl,
      resolveComicPageCurlGestureStartPolicy(
        targetSpreadIndex: 2, hasCurrentComposite: true, hasUnderneathComposite: true,
        sheetBounds: ReaderIntRect(left: 100, top: 0, right: 300, bottom: 300),
        transitionPolicy: ComicPageCurlTransitionPolicy.UseCurl))

  }
  @Test("incompatible transition yields to pager even when down is inside sheet") func test2()
    throws
  {

    assertEquals(
      ComicPageCurlGestureStartPolicy.YieldToPager,
      resolveComicPageCurlGestureStartPolicy(
        targetSpreadIndex: 2, hasCurrentComposite: true, hasUnderneathComposite: true,
        sheetBounds: ReaderIntRect(left: 100, top: 0, right: 300, bottom: 300),
        transitionPolicy: ComicPageCurlTransitionPolicy.YieldToPager))

  }
  @Test("missing adjacent target preserves pager fallback") func test3() throws {

    assertEquals(
      ComicPageCurlGestureStartPolicy.YieldToPager,
      resolveComicPageCurlGestureStartPolicy(
        targetSpreadIndex: nil, hasCurrentComposite: true, hasUnderneathComposite: true,
        sheetBounds: ReaderIntRect(left: 100, top: 0, right: 300, bottom: 300)))

  }
  @Test("missing composite preserves pager fallback") func test4() throws {

    assertEquals(
      ComicPageCurlGestureStartPolicy.YieldToPager,
      resolveComicPageCurlGestureStartPolicy(
        targetSpreadIndex: 2, hasCurrentComposite: true, hasUnderneathComposite: false,
        sheetBounds: ReaderIntRect(left: 100, top: 0, right: 300, bottom: 300)))

  }
  @Test("empty sheet bounds preserve pager fallback") func test5() throws {

    assertEquals(
      ComicPageCurlGestureStartPolicy.YieldToPager,
      resolveComicPageCurlGestureStartPolicy(
        targetSpreadIndex: 2, hasCurrentComposite: true, hasUnderneathComposite: true,
        sheetBounds: ReaderIntRect(left: 100, top: 0, right: 100, bottom: 300)))

  }
}
