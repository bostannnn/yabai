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
    assertEquals("38%", try comicPercentLabel(progress: 0.375))

  }

  @Test("both halves of a spread preview the same range in either direction")
  func bothHalves() {
    let pages = samplePages(count: 8)
    for direction in ComicReadingDirection.allCases {
      let spreads = buildComicPageSpreads(pages: pages, readingDirection: direction,
        useDoublePageSpreads: true, pageMetadataById: [:])
      func position(_ fraction: Float) -> ComicDockPosition {
        let index = spreads.indexOfPage(pageIndex: readerSeekPage(fraction, pages.count))
        return spreads.comicDockPosition(spreadIndex: index, pageCount: pages.count)
      }
      let expected = Float(2) / 7
      let first = position(Float(1) / 7)
      #expect(first == position(expected))
      #expect(first.positionLabel == "2–3 / 8")
      #expect(first.percentLabel == "38%")
      #expect(first.position == expected)
      #expect(!first.atEnd)
    }
  }

  @Test("a last RTL pair reaches the end while its anchor stays on the earlier page")
  func lastRTLPair() {
    let pages = samplePages(count: 5)
    let spreads = buildComicPageSpreads(pages: pages, readingDirection: .rtl,
      useDoublePageSpreads: true, pageMetadataById: [:])
    let position = spreads.comicDockPosition(spreadIndex: spreads.count - 1, pageCount: pages.count)
    #expect(position.positionLabel == "4–5 / 5")
    #expect(position.percentLabel == "100%")
    #expect(position.position == 1)
    #expect(position.atEnd)
    #expect(spreads.last?.resumePageIndex == 3)
  }
}
