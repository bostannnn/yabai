import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryCoverPlaceholderTest {
  @Test func readingFieldUsesTheVisibleJacket() {
    let book = seriesIssue(series: "Signal Flags", issue: "1")
    let generated = libraryCoverPlaceholderSpec(book).palette.container.toArgb()
    #expect(libraryReadingSwatches(book, artwork: nil).ambient == generated)
    let art = AppCoverSwatches(ambient: -1, ambientSecond: -16777216, accent: nil)
    #expect(libraryReadingSwatches(book, artwork: art) == art)
    let pending = libraryReadingSwatches(book, artwork: nil, loading: true)
    #expect(pending.ambient == Int32(bitPattern: 0xff000000))
    #expect(pending.ambientSecond == pending.ambient && pending.accent == nil)
    #expect(libraryReadingSwatches(book, artwork: art, loading: true) == art)
  }

  @Test("epub gets a title cover with its author") func test0() throws {
    let spec = libraryCoverPlaceholderSpec(
      item(
        title: "The Secret History", format: FormatType.EPUB,
        bookMetadata: BookMetadata(author: "Donna Tartt")))

    libraryAssertEqual(LibraryCoverPlaceholderStyle.TitleCover, spec.style)
    libraryAssertEqual("The Secret History", spec.heading)
    libraryAssertEqual("Donna Tartt", spec.byline)
    libraryAssertEqual("EPUB", spec.formatLabel)
    libraryAssertNil(spec.number)
  }

  @Test("pdf gets a title cover even when it has an issue number") func test1() throws {
    let spec = libraryCoverPlaceholderSpec(
      item(
        title: "Swamp Thing 52", format: FormatType.PDF,
        comicMetadata: ComicMetadata(series: "Swamp Thing", issueNumber: "52")))

    libraryAssertEqual(LibraryCoverPlaceholderStyle.TitleCover, spec.style)
    libraryAssertEqual("PDF", spec.formatLabel)
  }

  @Test("cbz with series and issue gets a series cover") func test2() throws {
    let spec = libraryCoverPlaceholderSpec(
      item(
        title: "Swamp Thing 052", format: FormatType.CBZ,
        comicMetadata: ComicMetadata(
          series: "Swamp Thing", issueTitle: "Natural Consequences", issueNumber: "#52")))

    libraryAssertEqual(LibraryCoverPlaceholderStyle.SeriesNumber, spec.style)
    libraryAssertEqual("Swamp Thing", spec.heading)
    libraryAssertEqual("#52", spec.number)
    libraryAssertNil(spec.numberPrefix)
    libraryAssertEqual("Natural Consequences", spec.byline)
  }

  @Test("cbr with only a volume shows the volume number") func test3() throws {
    let spec = libraryCoverPlaceholderSpec(
      item(
        title: "Chainsaw Man v04", format: FormatType.CBR,
        comicMetadata: ComicMetadata(series: "Chainsaw Man", volume: "Vol. 4")))

    libraryAssertEqual(LibraryCoverPlaceholderStyle.SeriesNumber, spec.style)
    libraryAssertEqual("4", spec.number)
    libraryAssertEqual("Vol.", spec.numberPrefix)
  }

  @Test("comic without a number falls back to a title cover with its writer") func test4() throws {
    let spec = libraryCoverPlaceholderSpec(
      item(
        title: "Look Back", format: FormatType.CBZ,
        comicMetadata: ComicMetadata(series: "Look Back", writers: ["Tatsuki Fujimoto"])))

    libraryAssertEqual(LibraryCoverPlaceholderStyle.TitleCover, spec.style)
    libraryAssertEqual("Tatsuki Fujimoto", spec.byline)
  }

  @Test("issues of one series share a color") func test5() throws {
    let first = libraryCoverPlaceholderSpec(seriesIssue(series: "Swamp Thing", issue: "52"))
    let second = libraryCoverPlaceholderSpec(seriesIssue(series: "swamp thing ", issue: "53"))

    libraryAssertEqual(first.palette, second.palette)
  }

  @Test("colors differ across titles and stay stable for one title") func test6() throws {
    let titles = ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"]
    let palettes = titles.map { title in
      libraryCoverPlaceholderSpec(item(title: title, format: FormatType.EPUB)).palette
    }

    #expect(palettes.asModelSet().count > 1)
    libraryAssertEqual(
      palettes,
      titles.map { title in
        libraryCoverPlaceholderSpec(item(title: title, format: FormatType.EPUB)).palette
      })
  }

  @Test("underscores in filename titles become spaces") func test7() throws {
    let spec = libraryCoverPlaceholderSpec(
      item(title: "Monumentalnoe_iskusstvo__SSSR", format: FormatType.PDF))

    libraryAssertEqual("Monumentalnoe iskusstvo SSSR", spec.heading)
  }

  @Test("a break inside a word splits it but a break at a space or between cjk characters does not")
  func test8() throws {
    #expect(splitsWordAt("Monumentalnoe", 6))
    #expect(!(splitsWordAt("The Secret History", 4)))
    #expect(!(splitsWordAt("さよなら絵梨", 3)))
    #expect(!(splitsWordAt("abc", 0)))
    #expect(!(splitsWordAt("abc", 3)))
  }

  @Test("different series usually get different colors") func test9() throws {
    let a = libraryCoverPlaceholderSpec(seriesIssue(series: "Swamp Thing", issue: "1")).palette
    let b = libraryCoverPlaceholderSpec(seriesIssue(series: "Chainsaw Man", issue: "1")).palette

    #expect(a != b)
  }
}

private func seriesIssue(
  series: String,
  issue: String
) -> ReadableItem {
  return item(
    title: "\(series) \(issue)", format: FormatType.CBZ,
    comicMetadata: ComicMetadata(series: series, issueNumber: issue))
}

private func item(
  title: String,
  format: FormatType,
  bookMetadata: BookMetadata? = nil,
  comicMetadata: ComicMetadata? = nil
) -> ReadableItem {
  return ReadableItem(
    id: "local:\(title)", sourceType: SourceType.LOCAL, libraryId: "local", title: title,
    format: format, bookMetadata: bookMetadata, comicMetadata: comicMetadata)
}
