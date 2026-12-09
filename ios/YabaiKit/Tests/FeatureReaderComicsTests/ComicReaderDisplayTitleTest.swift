import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicReaderDisplayTitleTest {
  @Test("an issue reads as its series and number, over its place in the series") func test0() throws
  {

    let item = displayTitleItem(
      title: "Neon-Ronin-002",
      comicMetadata: ComicMetadata(
        series: "Neon Ronin", issueTitle: "Neon Ronin #2", issueNumber: "2"))

    assertEquals(
      ComicReaderTitles(title: "Neon Ronin #2", subtitle: "Neon Ronin · issue 2"),
      comicReaderTitles(item: item))

  }
  @Test("an issue with a title of its own shows it under the number") func test1() throws {

    let item = displayTitleItem(
      title: "Swamp Thing (1986)",
      comicMetadata: ComicMetadata(
        series: "Swamp Thing (1986)", issueTitle: "Issue #52 - Natural Consequences",
        issueNumber: "52"))

    assertEquals(
      ComicReaderTitles(
        title: "Swamp Thing (1986) #52", subtitle: "Issue #52 - Natural Consequences"),
      comicReaderTitles(item: item))

  }
  @Test("a volume that is the series' year reads as the year") func test2() throws {

    let item = displayTitleItem(
      title: "Conan - The Legend 001",
      comicMetadata: ComicMetadata(series: "Conan: The Legend", volume: "2003", issueNumber: "1"))

    assertEquals(
      ComicReaderTitles(title: "Conan: The Legend #1", subtitle: "2003"),
      comicReaderTitles(item: item))

  }
  @Test("a Kavita volume reads as the series over Volume 1") func test3() throws {

    let item = displayTitleItem(
      title: "Chapter v1",
      comicMetadata: ComicMetadata(
        series: "Goodbye, Eri", issueTitle: "Chapter v1", issueNumber: "v1"))

    assertEquals(
      ComicReaderTitles(title: "Goodbye, Eri", subtitle: "Volume 1"), comicReaderTitles(item: item))

  }
  @Test("the series over the file title, or the title alone without a series") func test4() throws {

    assertEquals(
      ComicReaderTitles(title: "One Piece", subtitle: "Romance Dawn"),
      comicReaderTitles(
        item: displayTitleItem(
          title: "Romance Dawn", comicMetadata: ComicMetadata(series: "One Piece"))))
    assertEquals(
      ComicReaderTitles(title: "An Extraordinarily Long Comic Title", subtitle: nil),
      comicReaderTitles(
        item: displayTitleItem(title: "An Extraordinarily Long Comic Title", comicMetadata: nil)))
    assertEquals(
      ComicReaderTitles(title: "One Piece", subtitle: nil),
      comicReaderTitles(
        item: displayTitleItem(
          title: "One Piece", comicMetadata: ComicMetadata(series: "One Piece"))))

  }
  @Test("generated names and impossible numbers are left out") func test5() throws {

    let volume = displayTitleItem(
      title: "Chapter -100000", comicMetadata: ComicMetadata(series: "One Piece", volume: "2"))
    let badNumber = displayTitleItem(
      title: "Volume 2.cbz",
      comicMetadata: ComicMetadata(series: "One Piece", issueNumber: "-10000"))

    assertEquals(
      ComicReaderTitles(title: "One Piece", subtitle: "Volume 2"), comicReaderTitles(item: volume))
    assertEquals(
      ComicReaderTitles(title: "One Piece", subtitle: "Volume 2.cbz"),
      comicReaderTitles(item: badNumber))

  }
}
