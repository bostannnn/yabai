import CoreModel
import Foundation
import Testing

@testable import DataKavita

struct KavitaDtosTest {
  @Test("series detail maps archive chapters into Kavita comic items") func test01() async throws {

    let series =
      KavitaSeriesDto(
        id: 12, name: "Saga", format: 1, libraryId: 5, created: "2026-04-09T10:15:30",
        lastChapterAddedUtc: "2026-04-08T10:15:30Z", publishers: [KavitaPersonDto(name: "Image")],
        genres: [KavitaGenreTagDto(title: "Sci-Fi")], tags: [KavitaTagDto(title: "Space Opera")],
        language: "English"
      ).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: "secret",
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(volumes: [
      KavitaVolumeDto(
        id: 7, name: "1",
        chapters: [
          KavitaChapterDto(
            id: 21, range: "1", pages: 28, title: "Opening Shot", pagesRead: 9,
            lastReadingProgressUtc: "2026-04-07T06:00:00Z", volumeId: 7,
            releaseDate: "2012-03-14T00:00:00",
            writers: [KavitaPersonDto(name: "Brian K. Vaughan")],
            pencillers: [KavitaPersonDto(name: "Fiona Staples")],
            locations: [KavitaPersonDto(name: "Landfall"), KavitaPersonDto(name: "Wreath")])
        ])
    ]).toCatalogEntries(
      series: series,
    )

    let entry = entries.single()
    assertEquals(SourceType.KAVITA.remoteItemId("21"), entry.item.id)
    assertEquals(SourceType.KAVITA.remoteLibraryId("5"), entry.item.libraryId)
    assertEquals("21", entry.item.remoteId)
    assertEquals("7", entry.item.remoteFileId)
    assertEquals("12", entry.item.remoteFileType)
    assertEquals(FormatType.CBZ, entry.item.format)
    assertEquals("Saga", entry.item.comicMetadata?.series)
    assertEquals("Opening Shot", entry.item.comicMetadata?.issueTitle)
    assertEquals("1", entry.item.comicMetadata?.volume)
    assertEquals("1", entry.item.comicMetadata?.issueNumber)
    assertEquals(["Brian K. Vaughan"], entry.item.comicMetadata?.writers)
    assertEquals(["Fiona Staples"], entry.item.comicMetadata?.pencillers)
    assertEquals(["Image"], entry.item.comicMetadata?.publishers)
    assertEquals(["Sci-Fi"], entry.item.comicMetadata?.genres)
    assertEquals(["Space Opera"], entry.item.comicMetadata?.tags)
    assertEquals(["English"], entry.item.comicMetadata?.languages)
    assertEquals(["Landfall", "Wreath"], entry.item.comicMetadata?.locations)
    assertEquals(1_775_729_730_000, entry.item.addedAtEpochMillis)
    assertEquals(2012, entry.item.publishedYear)
    assertEquals(9, entry.progress?.page)
    assertFalse(entry.progress?.isFinished ?? true)
    assertFalse(entry.isExplicitUnreadReset)
    assertEquals(
      "https://kavita.example/api/Image/chapter-cover?chapterId=21&apiKey=secret",
      entry.item.coverUrl,
    )

  }
  @Test("series date added prefers series creation over newest chapter added timestamp")
  func test02() async throws {

    let series =
      KavitaSeriesDto(
        id: 12, name: "Saga", format: 1, libraryId: 5, created: "2026-04-01T10:15:30Z",
        lastChapterAddedUtc: "2026-04-09T10:15:30Z"
      ).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: "secret",
      ) ?? testFailure("Expected series entry.")

    assertEquals(1_775_038_530_000, series.addedAtEpochMillis)

  }
  @Test("series keeps the user's pages read and latest read date") func test03() async throws {

    let series =
      KavitaSeriesDto(
        id: 12, name: "Saga", format: 1, libraryId: 5, pagesRead: 40,
        latestReadDate: "2026-04-09T10:15:30.1234567"
      ).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: "secret",
      ) ?? testFailure("Expected series entry.")

    assertEquals(40, series.pagesRead)
    assertEquals("2026-04-09T10:15:30.1234567", series.latestReadDate)

  }
  @Test("series date added maps kavita local date time") func test04() async throws {

    let series =
      KavitaSeriesDto(id: 12, name: "Saga", format: 1, libraryId: 5, created: "2026-04-09T10:15:30")
      .toEntry(
        baseUrl: "https://kavita.example",
        apiKey: "secret",
      ) ?? testFailure("Expected series entry.")

    assertEquals(1_775_729_730_000, series.addedAtEpochMillis)

  }
  @Test("series format maps pdf book entries") func test05() async throws {

    let series =
      KavitaSeriesDto(id: 12, name: "Guide", format: 4, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: nil,
      ) ?? testFailure("Expected series entry.")

    assertEquals(FormatType.PDF, series.format)

  }
  @Test("chapter info file extension can resolve cbr archive format") func test06() async throws {

    let format = KavitaChapterInfoDto(pageDimensions: [
      KavitaFileDimensionDto(fileName: "Invincible 001.cbr")
    ]).resolvedFormat(fallback: FormatType.CBZ)

    assertEquals(FormatType.CBR, format)

  }
  @Test("series detail uses supplemental file extension to classify cbr chapters") func test07()
    async throws
  {

    let series =
      KavitaSeriesDto(id: 12, name: "Invincible", format: 1, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: nil,
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(chapters: [
      KavitaChapterDto(id: 21, pages: 22, title: "Issue 1")
    ]).toCatalogEntries(
      series: series,
      supplementalChapterInfoByChapterId: [
        "21": KavitaChapterInfoDto(pageDimensions: [
          KavitaFileDimensionDto(fileName: "Invincible 001.cbr")
        ])
      ],
    )

    assertEquals(FormatType.CBR, entries.single().item.format)

  }
  @Test("series detail uses chapter file extension to classify titled cbr chapters") func test08()
    async throws
  {

    let series =
      KavitaSeriesDto(id: 12, name: "Invincible", format: 1, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: nil,
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(chapters: [
      KavitaChapterDto(
        id: 21, pages: 22, title: "Issue 1",
        files: [
          KavitaChapterFileDto(filePath: "/comics/Invincible 001.cbr", format: 1)
        ])
    ]).toCatalogEntries(
      series: series,
    )

    assertEquals(FormatType.CBR, entries.single().item.format)

  }
  @Test("series detail uses duplicate chapter file metadata before deduping") func test09()
    async throws
  {

    let series =
      KavitaSeriesDto(id: 12, name: "Invincible", format: 1, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: nil,
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(
      chapters: [
        KavitaChapterDto(id: 21, pages: 22, title: "Issue 1")
      ],
      volumes: [
        KavitaVolumeDto(
          id: 7, name: "1",
          chapters: [
            KavitaChapterDto(
              id: 21, pages: 22, title: "Issue 1",
              files: [
                KavitaChapterFileDto(fileName: "Invincible 001.cbr", format: 1)
              ])
          ])
      ]
    ).toCatalogEntries(
      series: series,
    )

    assertEquals(1, entries.count)
    assertEquals(FormatType.CBR, entries.single().item.format)

  }
  @Test("series detail prefers file extension over earlier generic archive file format")
  func test10() async throws {

    let series =
      KavitaSeriesDto(id: 12, name: "Invincible", format: 1, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: nil,
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(chapters: [
      KavitaChapterDto(
        id: 21, pages: 22, title: "Issue 1",
        files: [
          KavitaChapterFileDto(format: 1),
          KavitaChapterFileDto(fileName: "Invincible 001.cbr", format: 1),
        ])
    ]).toCatalogEntries(
      series: series,
    )

    assertEquals(FormatType.CBR, entries.single().item.format)

  }
  @Test("series detail falls back from extensionless file name to file path format") func test11()
    async throws
  {

    let series =
      KavitaSeriesDto(id: 12, name: "Invincible", format: 1, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: nil,
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(chapters: [
      KavitaChapterDto(
        id: 21, pages: 22, title: "Issue 1",
        files: [
          KavitaChapterFileDto(
            fileName: "Invincible 001", filePath: "/comics/Invincible 001.cbr", format: 1)
        ])
    ]).toCatalogEntries(
      series: series,
    )

    assertEquals(FormatType.CBR, entries.single().item.format)

  }
  @Test("recent update marker maps kavita local date time") func test12() async throws {

    let update =
      KavitaGroupedSeriesDto(
        seriesId: 12, libraryId: 5, created: "2026-04-09T10:15:30", chapterId: 21, volumeId: 7,
        count: 1
      ).toUpdateEntry() ?? testFailure("Expected update entry.")

    assertEquals("12", update.seriesId)
    assertEquals(1_775_729_730_000, update.createdAtEpochMillis)

  }
  @Test("series detail merges unique volume chapters and ignores duplicates") func test13()
    async throws
  {

    let series =
      KavitaSeriesDto(id: 12, name: "Saga", format: 1, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: "secret",
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(
      specials: [
        KavitaChapterDto(id: 21, range: "1", pages: 28, title: "Opening Shot", volumeId: 7)
      ],
      chapters: [
        KavitaChapterDto(id: 21, range: "1", pages: 28, title: "Opening Shot", volumeId: 7)
      ],
      volumes: [
        KavitaVolumeDto(
          id: 7, name: "1",
          chapters: [
            KavitaChapterDto(id: 21, range: "1", pages: 28, title: "Opening Shot", volumeId: 7),
            KavitaChapterDto(id: 22, range: "2", pages: 30, title: "Second Shot", volumeId: 7),
          ])
      ]
    ).toCatalogEntries(
      series: series,
    )

    assertEquals(2, entries.count)
    assertEquals(["21", "22"], entries.map { $0.item.remoteId })
    assertEquals(["1", "1"], entries.map { $0.item.comicMetadata?.volume })

  }
  @Test("series detail dedupes repeated top level chapter ids") func test14() async throws {

    let series =
      KavitaSeriesDto(id: 12, name: "Saga", format: 1, libraryId: 5).toEntry(
        baseUrl: "https://kavita.example",
        apiKey: "secret",
      ) ?? testFailure("Expected series entry.")

    let entries = KavitaSeriesDetailDto(
      chapters: [
        KavitaChapterDto(id: 21, range: "1", pages: 28, title: "Opening Shot")
      ],
      storylineChapters: [
        KavitaChapterDto(id: 21, range: "1", pages: 28, title: "Opening Shot")
      ]
    ).toCatalogEntries(
      series: series,
    )

    assertEquals(1, entries.count)
    assertEquals("21", entries.single().item.remoteId)

  }
  @Test("zero page progress is treated as unread") func test15() async throws {

    let progress = KavitaProgressDto(
      chapterId: 21, pageNum: 0, lastModifiedUtc: "2026-04-07T06:00:00Z"
    ).toReadingProgress(
      itemId: SourceType.KAVITA.remoteItemId("21"),
      pageCount: 30,
    )

    assertNil(progress)

  }
  @Test("finished chapter progress clamps to the last local page") func test16() async throws {

    let progress = KavitaProgressDto(
      chapterId: 21, pageNum: 30, lastModifiedUtc: "2026-04-07T06:00:00Z"
    ).toReadingProgress(
      itemId: SourceType.KAVITA.remoteItemId("21"),
      pageCount: 30,
    )

    assertNotNil(progress)
    assertEquals(29, progress?.page)
    assertTrue(progress?.isFinished ?? false)
    assertEquals(1.0, progress?.percent)

  }
  @Test("chapter info converts finished local progress into Kavita terminal page number")
  func test17() async throws {

    let item = ReadableItem(
      id: SourceType.KAVITA.remoteItemId("21"), sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("5"), remoteId: "21", remoteFileId: "7",
      remoteFileType: "12", title: "Opening Shot", format: FormatType.CBZ, pageCount: 28)

    let update = KavitaChapterInfoDto(
      chapterNumber: "1", volumeId: 7, seriesId: 12, libraryId: 5, pages: 28
    ).toProgressUpdate(
      item: item,
      page: 27,
      isFinished: true,
      updatedAtEpochMillis: 1_775_046_600_000,
    )

    assertNotNil(update)
    assertEquals(28, update?.pageNum)
    assertEquals(7, update?.volumeId)
    assertEquals(12, update?.seriesId)
    assertEquals(5, update?.libraryId)

  }
  @Test("invalid generated chapter titles fall back to formatted volume name") func test18()
    async throws
  {

    let title = preferredKavitaIssueTitle(
      explicitTitle: "Chapter -100000",
      volumeName: "2",
    )

    assertEquals("Volume 2", title)

  }
  @Test("range and number are ignored as display title inputs") func test19() async throws {

    let title = preferredKavitaIssueTitle(
      explicitTitle: nil,
      volumeName: "2",
    )

    assertEquals("Volume 2", title)

  }
  @Test("negative or huge chapter tokens are rejected") func test20() async throws {

    assertFalse(isValidKavitaChapterToken(token: "-100000"))
    assertFalse(isValidKavitaChapterToken(token: "-1"))
    assertFalse(isValidKavitaChapterToken(token: "100000"))
    assertTrue(isValidKavitaChapterToken(token: "1099"))
    assertTrue(isValidKavitaChapterToken(token: "Special 1"))

  }
  @Test("chapter info metadata title is used when series detail title is missing") func test21()
    async throws
  {

    let title = KavitaChapterInfoDto(title: "One Piece v02.cbz", chapterTitle: "Romance Dawn")
      .preferredKavitaIssueTitleFallback(volumeName: nil)

    assertEquals("Romance Dawn", title)

  }
  @Test("chapter info filename fallback strips archive extension") func test22() async throws {

    let title = KavitaChapterInfoDto(pageDimensions: [
      KavitaFileDimensionDto(fileName: "One Piece Volume 02.cbz")
    ]).preferredKavitaIssueTitleFallback(volumeName: nil)

    assertEquals("One Piece Volume 02", title)

  }
  @Test("page image names do not replace volume fallback") func test23() async throws {

    let title = KavitaChapterInfoDto(pageDimensions: [
      KavitaFileDimensionDto(fileName: "001.jpg")
    ]).preferredKavitaIssueTitleFallback(volumeName: "2")

    assertEquals("Volume 2", title)

  }
  @Test("supplemental chapter info fetches only unique chapters with unresolved titles")
  func test24() async throws {

    var requestedChapterIds: [String] = []
    let supplementalInfo = try await KavitaSeriesDetailDto(
      chapters: [
        KavitaChapterDto(id: 21, pages: 22, title: "Issue 1"),
        KavitaChapterDto(id: 22, pages: 24),
      ],
      storylineChapters: [
        KavitaChapterDto(id: 22, pages: 24)
      ]
    ).resolveSupplementalChapterInfo { chapterId in
      requestedChapterIds.append(chapterId)
      return KavitaChapterInfoDto(pageDimensions: [
        KavitaFileDimensionDto(fileName: "Issue \(chapterId).cbr")
      ])
    }

    assertEquals(["22"], requestedChapterIds)
    assertEquals(["22"], supplementalInfo.keys)

  }
  @Test("progress update can be built from catalog item ids") func test25() async throws {

    let item = ReadableItem(
      id: SourceType.KAVITA.remoteItemId("42"), sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("5"), remoteId: "42", remoteFileId: "7",
      remoteFileType: "12", title: "Chapter 42", format: FormatType.CBZ, pageCount: 28)

    let update = item.toKavitaProgressUpdate(
      page: 3,
      isFinished: false,
      updatedAtEpochMillis: 123,
    )

    assertNotNil(update)
    assertEquals(5, update?.libraryId)
    assertEquals(12, update?.seriesId)
    assertEquals(7, update?.volumeId)
    assertEquals(42, update?.chapterId)
    assertEquals(3, update?.pageNum)
    assertEquals(123, update?.updatedAtEpochMillis)

  }
  @Test("finished catalog item progress update uses last page") func test26() async throws {

    let item = ReadableItem(
      id: SourceType.KAVITA.remoteItemId("42"), sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("5"), remoteId: "42", remoteFileId: "7",
      remoteFileType: "12", title: "Chapter 42", format: FormatType.CBZ, pageCount: 28)

    let update = item.toKavitaProgressUpdate(
      page: 3,
      isFinished: true,
      updatedAtEpochMillis: 123,
    )

    assertEquals(28, update?.pageNum)

  }
  @Test("unfinished progress update never reaches the page count") func test27() async throws {

    let item = ReadableItem(
      id: SourceType.KAVITA.remoteItemId("42"), sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("5"), remoteId: "42", remoteFileId: "7",
      remoteFileType: "12", title: "Chapter 42", format: FormatType.EPUB, pageCount: 30)

    let update = item.toKavitaProgressUpdate(
      page: 145,
      isFinished: false,
      updatedAtEpochMillis: 123,
    )

    assertEquals(29, update?.pageNum)

  }
  @Test("finished catalog item progress update requires known page count") func test28()
    async throws
  {

    let item = ReadableItem(
      id: SourceType.KAVITA.remoteItemId("42"), sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("5"), remoteId: "42", remoteFileId: "7",
      remoteFileType: "12", title: "Chapter 42", format: FormatType.CBZ, pageCount: nil)

    let update = item.toKavitaProgressUpdate(
      page: 3,
      isFinished: true,
      updatedAtEpochMillis: 123,
    )

    assertNil(update)

  }
}
