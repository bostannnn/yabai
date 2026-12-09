import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicReaderProgressOrientationTest {
  @Test("vertical scroll progress always uses ltr orientation") func test0() throws {

    assertEquals(
      ComicReadingDirection.ltr,
      comicProgressBarDirection(
        readerMode: ComicReaderMode.verticalScroll, readingDirection: ComicReadingDirection.rtl))

  }
  @Test("paged progress preserves configured reading direction") func test1() throws {

    assertEquals(
      ComicReadingDirection.rtl,
      comicProgressBarDirection(
        readerMode: ComicReaderMode.paged, readingDirection: ComicReadingDirection.rtl))

  }
}
