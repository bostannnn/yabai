import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicsReaderChromeLabelsTest {
  @Test("the dock and the Pages panel say where you are") func test0() throws {

    assertEquals("2–3 / 8", comicDockPositionLabel(pageIndexes: Set([2, 1]), pageCount: 8))
    assertEquals("5 / 8", comicDockPositionLabel(pageIndexes: Set([4]), pageCount: 8))
    assertEquals("Pages 2–3 of 8", comicPagesPositionLabel(pageIndexes: Set([1, 2]), pageCount: 8))
    assertEquals("Page 5 of 8", comicPagesPositionLabel(pageIndexes: Set([4]), pageCount: 8))
    assertEquals(
      "Neon Ronin #2 · 8 pages", comicPagesSubtitle(issueLabel: "Neon Ronin #2", pageCount: 8))
    assertEquals("38%", try comicPercentLabel(progress: 0.375))

  }
}
