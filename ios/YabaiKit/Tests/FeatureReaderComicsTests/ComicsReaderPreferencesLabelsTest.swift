import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicsReaderPreferencesLabelsTest {
  @Test("direction segments are words, not the LTR and RTL abbreviations") func test0() throws {

    assertEquals("Left to right", comicReadingDirectionLabel(direction: ComicReadingDirection.ltr))
    assertEquals("Right to left", comicReadingDirectionLabel(direction: ComicReadingDirection.rtl))

  }
  @Test("fit segments drop the verb the row label carries") func test1() throws {

    assertEquals(
      ["Screen", "Width", "Height"],
      ComicPageFitMode.allCases.map { comicPageFitLabel(fitMode: $0) })

  }
  @Test("every option has a distinct label") func test2() throws {

    assertEquals(
      ComicReadingDirection.allCases.count,
      ComicReadingDirection.allCases.map { comicReadingDirectionLabel(direction: $0) }.asSet().count
    )
    assertEquals(
      ComicPageFitMode.allCases.count,
      ComicPageFitMode.allCases.map { comicPageFitLabel(fitMode: $0) }.asSet().count)

  }
}
