import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicSpreadPreparationTest {
  @Test("preview state identity changes when spread page composition changes") func test0() throws {

    let pages = samplePreparationPages(count: 3)
    let pairedSpread = ComicPageSpread(
      id: "spread-1", pages: [ComicSpreadPage(spec: pages[1]), ComicSpreadPage(spec: pages[2])],
      pageIndexes: [1, 2], resumePageIndex: 1, progressLabel: "2-3 / 3")
    let soloSpreadWithReusedId = ComicPageSpread(
      id: "spread-1", pages: [ComicSpreadPage(spec: pages[1])], pageIndexes: [1],
      resumePageIndex: 1, progressLabel: "2 / 3")

    assertNotEquals(
      comicSpreadPreviewStateKey(spread: pairedSpread),
      comicSpreadPreviewStateKey(spread: soloSpreadWithReusedId))

  }
}
