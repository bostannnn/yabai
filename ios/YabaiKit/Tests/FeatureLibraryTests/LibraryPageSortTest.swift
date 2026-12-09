import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryPageSortTest {
  @Test("the caption gives the length and a series its issues") func test1() throws {
    libraryAssertEqual(
      "212 pages",
      libraryLengthLabel(pageCount: 212, seriesIssueCount: nil, locale: libraryTestLocale))
    libraryAssertEqual(
      "1,060 pages · 41 issues",
      libraryLengthLabel(pageCount: 1_060, seriesIssueCount: 41, locale: libraryTestLocale))
    libraryAssertEqual(
      "1 page", libraryLengthLabel(pageCount: 1, seriesIssueCount: nil, locale: libraryTestLocale))
    libraryAssertNil(
      libraryLengthLabel(pageCount: nil, seriesIssueCount: 8, locale: libraryTestLocale))
  }

  @Test("a derived length wins over the item's own") func test2() throws {
    let series = ReadableItem(
      id: "s", sourceType: SourceType.KAVITA, libraryId: "l", title: "S", format: FormatType.CBZ)
    let issue = series.copy {
      $0.id = "i"
      $0.pageCount = 24
    }

    libraryAssertEqual(244, ModelStringMap<Int>([("s", 244)]).pageCountOf(item: series))
    libraryAssertEqual(24, ModelStringMap<Int>().pageCountOf(item: issue))
    libraryAssertNil(ModelStringMap<Int>().pageCountOf(item: series))
  }
}
