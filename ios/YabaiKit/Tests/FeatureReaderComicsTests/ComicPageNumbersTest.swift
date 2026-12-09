import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPageNumbersTest {
  let pages = samplePages(count: 5)
  var portraitPageMetadata: ModelStringMap<ComicPageMetadata> {
    ModelStringMap(pages.map { ($0.id, ComicPageMetadata(width: 600, height: 900)) })
  }
  let landscape = ReaderIntSize(width: 1920, height: 1200)
  func spreads(_ direction: ComicReadingDirection) -> [ComicPageSpread] {
    buildComicPageSpreads(
      pages: pages, readingDirection: direction, useDoublePageSpreads: true,
      pageMetadataById: portraitPageMetadata)
  }
  @Test("pairedSpreadNumbersEachPageUnderItsCentre") func test0() throws {

    let spread = spreads(ComicReadingDirection.ltr)[1]

    let numbers = try spread.pageNumbers(
      pageCount: pages.count, containerSize: landscape, pageFitMode: ComicPageFitMode.FitPage)

    assertNumbers(
      expected: [
        ReaderPageNumber(label: "2 / 5", centerFraction: 560 / 1920),
        ReaderPageNumber(label: "3 / 5", centerFraction: 1360 / 1920),
      ], actual: numbers)

  }
  @Test("rightToLeftSpreadPutsTheFirstPageOnTheRight") func test1() throws {

    let spread = spreads(ComicReadingDirection.rtl)[1]

    let numbers = try spread.pageNumbers(
      pageCount: pages.count, containerSize: landscape, pageFitMode: ComicPageFitMode.FitPage)

    assertNumbers(
      expected: [
        ReaderPageNumber(label: "3 / 5", centerFraction: 560 / 1920),
        ReaderPageNumber(label: "2 / 5", centerFraction: 1360 / 1920),
      ], actual: numbers)

  }
  @Test("soloPageShowsOneNumberInTheMiddle") func test2() throws {

    let cover = spreads(ComicReadingDirection.ltr).first!

    assertEquals(
      [ReaderPageNumber(label: "1 / 5")],
      try cover.pageNumbers(
        pageCount: pages.count, containerSize: landscape, pageFitMode: ComicPageFitMode.FitPage))

  }
}
