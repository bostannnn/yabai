import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryBookPageModelTest {
  @Test func partialDownloadsRequireAllDistinctMembersOfThisSeries() throws {
    let first = kavitaIssue(id: "1")
    let second = kavitaIssue(id: "2")
    let series = try buildSeriesContainer(
      sourceType: .KAVITA, seriesKey: "kavita:library:k::7", issues: [first, second])
    var other = kavitaIssue(id: "3")
    other.remoteFileType = "8"
    let available: ModelStringSet = [first.id, other.id, series.id]
    let rows = libraryBookPageRelated(item: series, pool: [first, first, second, other, series])
    #expect(Set(rows.issues.map(\.id)) == [first.id, second.id])
    #expect(libraryBookPageRelated(item: series, pool: [first, other]).issues.isEmpty)
    #expect(rows.partialDownloadLabel(available) == "1 of 2 issues on device")
    #expect(rows.partialDownloadLabel([]) == nil)
    #expect(rows.partialDownloadLabel([first.id, second.id]) == nil)
    #expect(libraryBookPageRelated(item: series, pool: [first, other]).partialDownloadLabel(available) == nil)
  }

  @Test func seriesBylineRequiresTheSameWritersAcrossEveryIssue() throws {
    var first = kavitaIssue(id: "1")
    first.comicMetadata?.writers = ["Aster"]
    var second = kavitaIssue(id: "2")
    second.comicMetadata?.writers = ["Aster"]
    let series = try buildSeriesContainer(
      sourceType: .KAVITA, seriesKey: "kavita:library:k::7", issues: [first, second])
    #expect(libraryBookPageRelated(item: series, pool: [first, second]).seriesByline == "Aster")
    #expect(libraryBookPageRelated(item: series, pool: [first]).seriesByline == nil)
    second.comicMetadata?.writers = ["Another"]
    #expect(libraryBookPageRelated(item: series, pool: [first, second]).seriesByline == nil)
  }

  private let zone = TimeZone.gmt
  private let now = libraryTestMillis(2026, 10, 23, 15, 0)
  private let yesterday = libraryTestMillis(2026, 10, 22, 21, 0)

  @Test("a comic issue reads as its series and number, placed in the series") func test0() throws {
    let issue = issue(id: "2", number: "2", writers: ["Kira Vance"], pencillers: ["Dax Moreno"])
    let progress = ItemProgressSummary(
      label: "", fraction: 0.38, currentPage: 3, pageCount: 8, lastReadAtEpochMillis: yesterday)

    let text = try libraryBookPageText(
      item: issue, progress: progress, seriesPosition: LibrarySeriesPosition(index: 2, count: 3),
      nowMillis: now, zone: zone)

    libraryAssertEqual("Neon Ronin #2", text.title)
    libraryAssertEqual("Neon Ronin · 2 of 3", text.seriesLine)
    libraryAssertEqual("Kira Vance, Dax Moreno", text.creators)
    libraryAssertEqual("Continue · page 3 of 8", text.primaryAction)
    libraryAssertEqual("38% · read yesterday", text.progressLine)
    libraryAssertEqual("3 / 8", text.progressPages)
    libraryAssertEqual(
      [
        LibraryBookPageFact(label: "Format", value: "CBZ"),
        LibraryBookPageFact(label: "Pages", value: "8"),
      ], Array(text.facts.prefix(2)))
  }

  @Test("an EPUB lists its chapters once the reader has counted them, and when it was added")
  func test1() throws {
    let added = libraryTestMillis(2026, 10, 21, 9, 0)
    let book = book(id: "g", title: "Glass Meridian").copy { $0.addedAtEpochMillis = added }

    libraryAssertEqual(
      [
        LibraryBookPageFact(label: "Format", value: "EPUB"),
        LibraryBookPageFact(label: "Added", value: "21 Oct"),
      ],
      try libraryBookPageText(
        item: book, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone
      ).facts)
    let read = ItemProgressSummary(label: "", fraction: 0.3, chapter: 2, chapterCount: 6)
    libraryAssertEqual(
      [
        LibraryBookPageFact(label: "Format", value: "EPUB"),
        LibraryBookPageFact(label: "Chapters", value: "6"),
        LibraryBookPageFact(label: "Added", value: "21 Oct"),
      ],
      try libraryBookPageText(
        item: book, progress: read, seriesPosition: nil, nowMillis: now, zone: zone
      ).facts)
  }

  @Test("a Grimmory EPUB has its printed pages, a Kavita EPUB only its chapters") func test2()
    throws
  {
    let read = ItemProgressSummary(label: "", fraction: 0.3, chapter: 2, chapterCount: 24)
    let grimmory = book(id: "g", title: "Glass Meridian")
      .copy {
        $0.sourceType = SourceType.GRIMMORY
        $0.isLocalImport = false
        $0.pageCount = 352
      }
    let kavita = grimmory.copy {
      $0.sourceType = SourceType.KAVITA
      $0.pageCount = 31
    }

    libraryAssertEqual(
      [
        LibraryBookPageFact(label: "Format", value: "EPUB"),
        LibraryBookPageFact(label: "Pages", value: "352"),
      ],
      try libraryBookPageText(
        item: grimmory, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone
      ).facts)
    libraryAssertEqual(
      [
        LibraryBookPageFact(label: "Format", value: "EPUB"),
        LibraryBookPageFact(label: "Pages", value: "352"),
        LibraryBookPageFact(label: "Chapters", value: "24"),
      ],
      try libraryBookPageText(
        item: grimmory, progress: read, seriesPosition: nil, nowMillis: now, zone: zone
      ).facts)
    libraryAssertEqual(
      [
        LibraryBookPageFact(label: "Format", value: "EPUB"),
        LibraryBookPageFact(label: "Chapters", value: "24"),
      ],
      try libraryBookPageText(
        item: kavita, progress: read, seriesPosition: nil, nowMillis: now, zone: zone
      ).facts)
  }

  @Test("the year it came out follows the publisher") func test3() throws {
    let book = book(id: "g", title: "Glass Meridian").copy {
      $0.publishedYear = 2021
      $0.bookMetadata = BookMetadata(publishers: ["Harbour & Pike"])
    }

    libraryAssertEqual(
      [
        LibraryBookPageFact(label: "Format", value: "EPUB"),
        LibraryBookPageFact(label: "Publisher", value: "Harbour & Pike"),
        LibraryBookPageFact(label: "Published", value: "2021"),
      ],
      try libraryBookPageText(
        item: book, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone
      ).facts)
  }

  @Test("a loaded description replaces the library's start of it") func test4() throws {
    let book = book(id: "g", title: "Glass Meridian").copy {
      $0.description = "When the great lens"
    }

    libraryAssertEqual(
      "When the great lens",
      try libraryBookPageText(
        item: book, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone
      ).description)
    libraryAssertEqual(
      "When the great lens cracks.",
      try libraryBookPageText(
        item: book, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone,
        description: "When the great lens cracks."
      ).description)
  }

  @Test("an added date from another year carries the year") func test5() throws {
    let lastYear = libraryTestMillis(2025, 3, 2, 9, 0)

    libraryAssertEqual(
      "2 Mar 2025", libraryAddedLabel(addedAtEpochMillis: lastYear, nowMillis: now, zone: zone))
    libraryAssertNil(libraryAddedLabel(addedAtEpochMillis: nil, nowMillis: now, zone: zone))
  }

  @Test("removing a file or a download is a removal, downloading is not") func test6() throws {
    libraryAssertEqual(
      [LibraryBookFileAction.RemoveImported, LibraryBookFileAction.RemoveDownload],
      LibraryBookFileAction.allCases.filter { $0.isRemoval })
  }

  @Test("a Kavita volume reads as its series and volume, not Chapter v1") func test7() throws {
    let volume = issue(id: "v1", number: "v1", series: "Chainsaw Man").withValue { item in
      item.copy { $0.comicMetadata = item.comicMetadata?.copy { $0.issueTitle = "Chapter v1" } }
    }

    let text = try libraryBookPageText(
      item: volume, progress: nil, seriesPosition: LibrarySeriesPosition(index: 1, count: 24),
      nowMillis: now, zone: zone)

    libraryAssertEqual("Chainsaw Man", text.title)
    libraryAssertEqual("Volume 1 · 1 of 24", text.seriesLine)
  }

  @Test("the primary action follows the reading state") func test8() throws {
    let book = book(id: "b", title: "The Salt Orchard")
    libraryAssertEqual(
      "Start reading",
      try libraryBookPageText(
        item: book, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone
      ).primaryAction)
    libraryAssertEqual(
      "Continue · chapter 4 of 6",
      try libraryBookPageText(
        item: book,
        progress: ItemProgressSummary(label: "", fraction: 0.5, chapter: 4, chapterCount: 6),
        seriesPosition: nil, nowMillis: now, zone: zone
      )
      .primaryAction)
    libraryAssertEqual(
      "Read again",
      try libraryBookPageText(
        item: book, progress: ItemProgressSummary(label: "", fraction: 1, isFinished: true),
        seriesPosition: nil, nowMillis: now, zone: zone
      ).primaryAction)
    let series = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "kavita:library:k::7", issues: [kavitaIssue(id: "1"), kavitaIssue(id: "2")])
    libraryAssertEqual(
      "Show issues",
      try libraryBookPageText(
        item: series, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone
      ).primaryAction)
    libraryAssertEqual(
      "2 issues",
      try libraryBookPageText(
        item: series, progress: nil, seriesPosition: nil, nowMillis: now, zone: zone
      ).seriesLine)
  }

  @Test("descriptions lose their markup but keep paragraphs") func test9() throws {
    libraryAssertEqual(
      "Kai has one night.\nThe second issue & more.",
      plainTextDescription("<p>Kai has <b>one</b> night.</p><p>The second issue &amp; more.</p>"))
    libraryAssertEqual("Line one\nLine two", plainTextDescription("Line one<br/>Line two"))
    // Kavita's AniList summaries end with Markdown links.
    libraryAssertEqual(
      "Yuta meets Eri. Official English",
      plainTextDescription(
        "Yuta meets Eri. [Official English](https://www.viz.com/manga-books/goodbye-eri/7484)"))
    libraryAssertEqual("A [bracketed] aside", plainTextDescription("A [bracketed] aside"))
  }

  @Test("languages read as names, not codes") func test10() throws {
    libraryAssertEqual("English", libraryLanguageName("en", locale: Locale(identifier: "en")))
    libraryAssertEqual("Japanese", libraryLanguageName("ja", locale: Locale(identifier: "en")))
    libraryAssertEqual(
      "Portuguese (Brazil)", libraryLanguageName("pt-BR", locale: Locale(identifier: "en")))
    libraryAssertEqual("English", libraryLanguageName("English", locale: Locale(identifier: "en")))
  }

  @Test("more by the author shows one book per other series, by name") func test11() throws {
    // Kavita volumes are all titled "Chapter vN"; the row used to sort on that.
    func volume(id: String, series: String, number: String) -> ReadableItem {
      return issue(id: id, number: number, series: series, writers: ["Fujimoto Tatsuki"]).withValue
      { item in
        item.copy {
          $0.title = "Chapter \(number)"
          $0.comicMetadata = item.comicMetadata?.copy { $0.issueTitle = "Chapter \(number)" }
        }
      }
    }
    let eri = volume(id: "eri", series: "Goodbye, Eri", number: "v1")
    let pool = [
      volume(id: "csm10", series: "Chainsaw Man", number: "v10"),
      volume(id: "fp1", series: "Fire Punch", number: "v1"),
      volume(id: "csm1", series: "Chainsaw Man", number: "v1"),
      volume(id: "fp2", series: "Fire Punch", number: "v2"),
      eri,
    ]

    let related = libraryBookPageRelated(item: eri, pool: pool)

    libraryAssertEqual(["csm1", "fp1"], related.moreByAuthor.map { $0.remoteId })
  }

  @Test("similar shows one book per series") func test12() throws {
    let item = issue(id: "x", number: "1", series: "Chainsaw Man", genres: ["Action", "Horror"])
    let fire = (1...4).map { number in
      issue(
        id: "f\(number)", number: "\(number)", series: "Fire Punch", genres: ["Action", "Horror"])
    }
    let other = issue(id: "o", number: "1", series: "Dorohedoro", genres: ["Action", "Horror"])

    let related = libraryBookPageRelated(item: item, pool: fire + [other, item])

    // Ties go by title: Dorohedoro, then the first Fire Punch volume only.
    libraryAssertEqual(["o", "f1"], related.similar.map { $0.remoteId })
  }

  @Test("last read reads as a day, not a timestamp") func test13() throws {
    libraryAssertEqual(
      "read today",
      libraryLastReadLabel(lastReadAtEpochMillis: now - 60_000, nowMillis: now, zone: zone))
    libraryAssertEqual(
      "read yesterday",
      libraryLastReadLabel(lastReadAtEpochMillis: yesterday, nowMillis: now, zone: zone))
    libraryAssertEqual(
      "read 3 days ago",
      libraryLastReadLabel(lastReadAtEpochMillis: now - 3 * DayMillis, nowMillis: now, zone: zone))
    #expect(
      libraryLastReadLabel(lastReadAtEpochMillis: now - 30 * DayMillis, nowMillis: now, zone: zone)!
        .hasPrefix("read on 23 "))
    libraryAssertNil(libraryLastReadLabel(lastReadAtEpochMillis: 0, nowMillis: now, zone: zone))
  }

  @Test("related rows show the series in order, then the author, then similar books") func test14()
    throws
  {
    let first = issue(id: "1", number: "1", genres: ["Action", "Cyberpunk"])
    let second = issue(id: "2", number: "2", genres: ["Action", "Cyberpunk"])
    let third = issue(id: "3", number: "3")
    let byWriter = issue(id: "w", number: "1", series: "Hollow Moon", writers: ["Kira Vance"])
    let similar = issue(
      id: "s", number: "1", series: "Star Courier", genres: ["cyberpunk", "Action"])
    let unrelated = issue(id: "u", number: "1", series: "Glass", genres: ["Action"])

    let related = libraryBookPageRelated(
      item: second.copy {
        $0.comicMetadata = second.comicMetadata?.copy { $0.writers = ["Kira Vance"] }
      }, pool: [third, similar, first, byWriter, unrelated, second])

    libraryAssertEqual("Neon Ronin", related.seriesName)
    libraryAssertEqual(LibrarySeriesPosition(index: 2, count: 3), related.seriesPosition)
    libraryAssertEqual(["1", "3"], related.moreInSeries.map { $0.remoteId })
    libraryAssertEqual("Kira Vance", related.authorName)
    libraryAssertEqual(["w"], related.moreByAuthor.map { $0.remoteId })
    // Sharing two genres or tags counts as similar; series mates are already in their row.
    libraryAssertEqual(["s"], related.similar.map { $0.remoteId })
  }

  @Test("a series container is compared with other series, not with issues") func test15() throws {
    let container = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "kavita:library:k::7", issues: [kavitaIssue(id: "1")])
    let related = libraryBookPageRelated(
      item: container, pool: [container, kavitaIssue(id: "1"), kavitaIssue(id: "2")])

    libraryAssertNil(related.seriesName)
    #expect(related.moreInSeries.isEmpty)
    #expect(related.moreByAuthor.isEmpty)
  }

  @Test("a book started and not finished can go back to unread") func test16() throws {
    let grimmory = book(id: "g", title: "Book").copy {
      $0.sourceType = SourceType.GRIMMORY
      $0.isLocalImport = false
    }
    #expect(
      libraryBookCanMarkUnread(
        item: grimmory, progress: ItemProgressSummary(label: "", fraction: 0.4)))
    #expect(!(libraryBookCanMarkUnread(item: grimmory, progress: nil)))
    #expect(
      !(libraryBookCanMarkUnread(
        item: grimmory, progress: ItemProgressSummary(label: "", fraction: 0))))
    // Finished: the tile itself says Mark unread.
    #expect(
      !(libraryBookCanMarkUnread(
        item: grimmory, progress: ItemProgressSummary(label: "", fraction: 1, isFinished: true))))
  }

  @Test("read and file actions follow the source and the file") func test17() throws {
    let grimmory = book(id: "g", title: "Book").copy {
      $0.sourceType = SourceType.GRIMMORY
      $0.isLocalImport = false
    }
    libraryAssertEqual(
      LibraryBookReadAction.MarkFinished, libraryBookReadAction(item: grimmory, progress: nil))
    libraryAssertEqual(
      LibraryBookReadAction.MarkFinished,
      libraryBookReadAction(item: grimmory, progress: ItemProgressSummary(label: "", fraction: 0.4))
    )
    libraryAssertEqual(
      LibraryBookReadAction.MarkUnread,
      libraryBookReadAction(
        item: grimmory, progress: ItemProgressSummary(label: "", fraction: 1, isFinished: true)))
    let local = book(id: "l", title: "Local")
    libraryAssertEqual(
      LibraryBookReadAction.MarkFinished, libraryBookReadAction(item: local, progress: nil))
    libraryAssertEqual(
      [LibraryBookFileAction.RemoveImported],
      libraryBookFileActions(item: local, actionContext: LibraryItemActionContext()))
    libraryAssertEqual(
      [LibraryBookFileAction.Downloading],
      libraryBookFileActions(
        item: grimmory,
        actionContext: LibraryItemActionContext(downloadingItemIds: ModelStringSet([grimmory.id]))))
    #expect(
      libraryBookFileActions(item: grimmory, actionContext: LibraryItemActionContext()).isEmpty)
  }
}

private let DayMillis: Int64 = 24 * 60 * 60 * 1000

private func issue(
  id: String,
  number: String,
  series: String = "Neon Ronin",
  writers: [String] = [],
  pencillers: [String] = [],
  genres: [String] = []
) -> ReadableItem {
  return ReadableItem(
    id: "local:item:\(id)", sourceType: SourceType.LOCAL, libraryId: "local", remoteId: id,
    isLocalImport: true, title: "\(series) \(number)", format: FormatType.CBZ, pageCount: 8,
    comicMetadata: ComicMetadata(
      series: series, issueNumber: number, writers: writers, pencillers: pencillers, genres: genres)
  )
}

private func book(
  id: String,
  title: String
) -> ReadableItem {
  return ReadableItem(
    id: "local:item:\(id)", sourceType: SourceType.LOCAL, libraryId: "local", isLocalImport: true,
    title: title, format: FormatType.EPUB, bookMetadata: BookMetadata(author: "Mira Kalden"))
}

private func kavitaIssue(id: String) -> ReadableItem {
  return ReadableItem(
    id: "kavita:item:\(id)", sourceType: SourceType.KAVITA, libraryId: "kavita:library:k",
    remoteId: id, remoteFileType: "7", title: "Akira \(id)", format: FormatType.CBZ,
    comicMetadata: ComicMetadata(series: "Akira", issueNumber: id))
}
