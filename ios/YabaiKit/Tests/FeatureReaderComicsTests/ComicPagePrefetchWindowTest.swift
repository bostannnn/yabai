import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPagePrefetchWindowTest {
  @Test("candidate indexes bias forward pages for continuous reading") func test0() throws {

    assertEquals(
      [6, 7, 4],
      continuousReaderPrefetchWindow().candidateIndexes(settledPageIndex: 5, pageCount: 20))

  }
  @Test("candidate indexes clamp to valid page bounds") func test1() throws {

    assertEquals(
      [1, 2],
      try ComicPagePrefetchWindow(forwardCount: 4, backwardCount: 3).candidateIndexes(
        settledPageIndex: 0, pageCount: 3))

  }
  @Test("placeholder height follows page metadata aspect ratio") func test2() throws {

    assertEquals(
      960,
      continuousReaderPlaceholderHeight(
        contentWidth: 480, metadata: ComicPageMetadata(width: 1200, height: 2400)))

  }
  @Test("fallback placeholder reserves at least most of the viewport") func test3() throws {

    assertEquals(
      680, continuousReaderFallbackPlaceholderHeight(contentWidth: 420, viewportHeight: 800))

  }
}
