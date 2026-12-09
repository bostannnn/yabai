import CoreModel
import Foundation
import Testing

@testable import DataGrimmory

struct GrimmoryDtosTest {
  @Test
  func mapsLoginResponseToSession() throws {
    let session = try testJSON(
      "\n            {\n              \"accessToken\": \"access-token\",\n              \"refreshToken\": \"refresh-token\",\n              \"isDefaultPassword\": \"false\"\n            }\n            ",
    ).toLoginSession()

    assertEquals("access-token", session.accessToken)
    assertEquals("refresh-token", session.refreshToken)
    assertEquals(false, session.isDefaultPassword)
  }

  @Test
  func mapsSnakeCaseLoginResponseToSession() throws {
    let session = try testJSON(
      "\n            {\n              \"access_token\": \"access-token\",\n              \"refresh_token\": \"refresh-token\"\n            }\n            ",
    ).toLoginSession()

    assertEquals("access-token", session.accessToken)
    assertEquals("refresh-token", session.refreshToken)
  }

  @Test
  func mapsLibraryToGrimmoryDomainModel() throws {
    let library = GrimmoryLibraryDto(
      id: 42,
      name: "Books",
    ).toDomain()

    guard let library else {
      Issue.record("Missing library")
      return
    }
    assertEquals(SourceType.GRIMMORY.remoteLibraryId("42"), library.id)
    assertEquals("42", library.remoteId)
    assertEquals(.GRIMMORY, library.sourceType)
    assertEquals("Books", library.title)
  }

  @Test
  func mapsEpubBookToReadableItem() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        id: 99,
        fileName: "a-book.epub",
        bookType: "EPUB",
        extension: "epub",
      ),
      title: "Fallback title",
      addedOn: "2026-04-01T12:30:00Z",
      metadata: GrimmoryBookMetadataDto(
        title: "Domain title",
        description: "A useful description",
        pageCount: 320,
        authors: ["Ada Author"],
        publisher: "Tor",
        categories: ["Literary Fiction"],
        tags: ["Speculative"],
        moods: ["Dark", " ", "Tense", "dark"],
        language: "English",
        publishedDate: "2021-05-04",
      ),
    ).toDomain(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(2021, item.publishedYear)
    assertEquals(SourceType.GRIMMORY.remoteItemId("12"), item.id)
    assertEquals("12", item.remoteId)
    assertEquals(SourceType.GRIMMORY.remoteLibraryId("4"), item.libraryId)
    assertEquals(.GRIMMORY, item.sourceType)
    assertEquals(.EPUB, item.format)
    assertEquals(.BOOK, item.kind)
    assertEquals("Domain title", item.title)
    assertEquals("Ada Author", item.bookMetadata?.author)
    assertEquals(["Ada Author"], item.bookMetadata?.authors)
    assertEquals(["Tor"], item.bookMetadata?.publishers)
    assertEquals(["Literary Fiction"], item.bookMetadata?.genres)
    assertEquals(["Speculative"], item.bookMetadata?.tags)
    assertEquals(["English"], item.bookMetadata?.languages)
    assertEquals(["Dark", "Tense"], item.bookMetadata?.moods)
    assertEquals(320, item.pageCount)
    assertEquals("https://grimmory.example/api/v1/media/book/12/cover", item.coverUrl)
    assertEquals(1_775_046_600_000, item.addedAtEpochMillis)
  }

  @Test
  func coverUrlIsTheFullCoverVersionedByItsDateAndIgnoresProviderThumbnails() throws {
    let book = try testDecode(
      GrimmoryBookDto.self,
      "\n            {\n              \"id\": 12,\n              \"libraryId\": 4,\n              \"primaryFile\": {\"bookType\": \"EPUB\", \"extension\": \"epub\"},\n              \"metadata\": {\n                \"thumbnailUrl\": \"https://books.google.com/books/content?id=abc&zoom=1\",\n                \"coverUpdatedOn\": \"2026-03-29T20:37:32Z\"\n              }\n            }\n            ",
    )

    let item = book.toDomain(baseUrl: "https://grimmory.example/")

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(
      "https://grimmory.example/api/v1/media/book/12/cover?v=1774816652000",
      item.coverUrl,
    )
  }

  @Test
  func mapsComicArchiveFormatsToComicItems() throws {
    let item = GrimmoryBookDto(
      id: 7,
      libraryId: 2,
      primaryFile: GrimmoryBookFileDto(
        bookType: "CBX",
        extension: "cbr",
      ),
      metadata: GrimmoryBookMetadataDto(
        title: "Issue title",
        seriesName: "Series",
        seriesNumber: 3,
      ),
    ).toDomain(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(.CBR, item.format)
    assertEquals(.COMIC, item.kind)
  }

  @Test
  func skipsUnsupportedBookFormats() throws {
    let item = GrimmoryBookDto(
      id: 7,
      libraryId: 2,
      primaryFile: GrimmoryBookFileDto(
        bookType: "MOBI",
        extension: "mobi",
      ),
    ).toDomain(
      baseUrl: "https://grimmory.example",
    )

    assertNil(item)
  }

  @Test
  func mapsEpubProgressWithBookFileIdToCurrentGrimmoryProgressPayload() throws {
    let request = try GrimmoryEpubProgressUpdate(
      bookId: "12",
      bookFileId: "99",
      cfi: "epubcfi(/6/2)",
      href: "chapter.xhtml",
      percent: 1.2,
    ).toRequestDto()

    assertEquals(12, request.bookId)
    assertNil(request.deprecatedEpubProgress)
    assertEquals(99, request.fileProgress?.bookFileId)
    assertEquals("epubcfi(/6/2)", request.fileProgress?.positionData)
    assertEquals("chapter.xhtml", request.fileProgress?.positionHref)
    assertEquals(100, request.fileProgress?.progressPercent)
  }

  @Test
  func mapsEpubProgressWithoutBookFileIdToDeprecatedFallbackPayload() throws {
    let request = try GrimmoryEpubProgressUpdate(
      bookId: "12",
      bookFileId: nil,
      cfi: "epubcfi(/6/2)",
      percent: -1.0,
    ).toRequestDto()

    assertEquals(12, request.bookId)
    assertNil(request.fileProgress)
    assertEquals("epubcfi(/6/2)", request.deprecatedEpubProgress?.cfi)
    assertEquals(0, request.deprecatedEpubProgress?.percentage)
  }

  @Test
  func mapsFinishedProgressUpdateToFinishedRequestPayload() throws {
    let request = try GrimmoryProgressUpdate(
      bookId: "12",
      bookFileId: "99",
      bookType: "EPUB",
      positionData: "100",
      percent: 1.0,
      isFinished: true,
      updatedAtEpochMillis: 1_775_131_200_000,
    ).toRequestDto()

    assertEquals("2026-04-02T12:00:00Z", request.dateFinished?.content)
    assertEquals(100, request.fileProgress?.progressPercent)
  }

  @Test
  func mapsUnreadResetToExplicitFinishedClearPayload() throws {
    let request = try GrimmoryProgressUpdate(
      bookId: "12",
      bookFileId: "99",
      bookType: "EPUB",
      positionData: "0",
      percent: 0.0,
      clearsFinishedState: true,
    ).toRequestDto()

    assertEquals(.null, request.dateFinished)
  }

  @Test
  func serializesUnreadResetWithExplicitNullFinishedField() throws {
    let body = try testEncode(
      GrimmoryProgressUpdate(
        bookId: "12",
        bookFileId: "99",
        bookType: "EPUB",
        positionData: "0",
        percent: 0.0,
        clearsFinishedState: true,
      ).toRequestDto(),
    )

    assertTrue(body.contains("\"dateFinished\":null"))
  }

  @Test
  func mapsGrimmoryPercentScaleToLocalFraction() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      lastReadTime: "2026-04-01T12:30:00Z",
      epubProgress: GrimmoryEpubProgressDto(
        percentage: 1,
      ),
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(0.01, item.progress?.percent ?? 0.0, 0.0001)
    assertEquals(1_775_046_600_000, item.progress?.updatedAtEpochMillis)
  }

  @Test
  func mapsFinishedBookStatusToFinishedProgress() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      dateFinished: "2026-04-02T12:00:00Z",
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(1.0, item.progress?.percent ?? 0.0, 0.0001)
    assertTrue(item.progress?.isFinished ?? false)
    assertEquals(1_775_131_200_000, item.progress?.updatedAtEpochMillis)
  }

  @Test
  func keepsThePlaceOfABookReadingAgainAfterItsFinishDate() throws {
    // Grimmory switched the book back to Reading when the place went back, and kept the date.
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      lastReadTime: "2026-04-03T12:00:00Z",
      dateFinished: "2026-04-02T12:00:00Z",
      readStatus: "READING",
      epubProgress: GrimmoryEpubProgressDto(
        percentage: 30,
      ),
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(0.3, item.progress?.percent ?? 0.0, 0.0001)
    assertEquals(false, item.progress?.isFinished)
    assertEquals("2026-04-02T12:00:00Z", item.dateFinished)
  }

  @Test
  func keepsTheFinishOfABookReadingAgainWithoutAPlace() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      dateFinished: "2026-04-02T12:00:00Z",
      readStatus: "READING",
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertTrue(item.progress?.isFinished ?? false)
    assertEquals(false, item.isExplicitUnreadReset)
  }

  @Test
  func treatsZeroCfiAndZeroPercentAsUnread() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      lastReadTime: "2026-04-17T19:25:51Z",
      epubProgress: GrimmoryEpubProgressDto(
        cfi: "0",
        percentage: 0,
      ),
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertNil(item.progress)
    assertEquals(true, item.isExplicitUnreadReset)
  }

  @Test
  func unreadBookMarksExplicitReset() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      lastReadTime: nil,
      pdfProgress: nil,
      epubProgress: nil,
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertNil(item.progress)
    assertEquals(true, item.isExplicitUnreadReset)
  }

  @Test
  func unreadBookDoesNotMarkExplicitResetWhenProgressStateWasStripped() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      lastReadTime: nil,
      pdfProgress: nil,
      epubProgress: nil,
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
      progressStateIncluded: false,
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertNil(item.progress)
    assertEquals(false, item.isExplicitUnreadReset)
  }

  @Test
  func keepsMeaningfulCfiProgress() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "EPUB",
        extension: "epub",
      ),
      lastReadTime: "2026-04-17T19:25:51Z",
      epubProgress: GrimmoryEpubProgressDto(
        cfi: "epubcfi(/6/14!/4/2/10)",
        href: "OPS/ch2.xhtml",
        percentage: 50,
      ),
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(0.5, item.progress?.percent ?? 0.0, 0.0001)
    assertEquals(false, item.isExplicitUnreadReset)
  }

  @Test
  func webReaderProgressBecomesAnEncodedChapterLocatorCarryingTheCfi() throws {
    // Grimmory's web reader saves its contents entry's href, decoded and with its anchor.
    let progress = try epubProgressPull(
      GrimmoryEpubProgressDto(
        cfi: "epubcfi(/6/12!/4/2[ch3]/120/1:0)",
        href: "OEBPS/Text/Глава 3.xhtml#ch3",
        percentage: 39,
      ),
    )

    assertEquals(.CFI, progress.locatorType)
    let locator = try testJSON(#require(progress.cfi))
    assertEquals(
      "OEBPS/Text/%D0%93%D0%BB%D0%B0%D0%B2%D0%B0%203.xhtml#ch3",
      locator["href"]?.content,
    )
    let locations = try #require(locator["locations"])
    assertEquals(
      "epubcfi(/6/12!/4/2[ch3]/120/1:0)",
      locations["fragments"]?.elements?.single().content,
    )
    assertEquals(0.39, try #require(locations["totalProgression"]).double, 0.0001)
    assertNil(locations["progression"])
  }

  @Test
  func chapterProgressWithoutCfiBecomesAChapterLocatorAtThatProgress() throws {
    // What Kobo devices and this app save: the chapter file and how far into it.
    let progress = try epubProgressPull(
      GrimmoryEpubProgressDto(
        href: "OEBPS/text/part06.xhtml",
        percentage: 46.9,
        contentSourceProgressPercent: 40,
      ),
    )

    assertEquals(.CFI, progress.locatorType)
    let locator = try testJSON(#require(progress.cfi))
    assertEquals("OEBPS/text/part06.xhtml", locator["href"]?.content)
    let locations = try #require(locator["locations"])
    assertNil(locations["fragments"])
    assertEquals(0.4, try #require(locations["progression"]).double, 0.0001)
    assertEquals(0.469, try #require(locations["totalProgression"]).double, 0.0001)
  }

  @Test
  func readerLocatorTheAppUploadedAsTheCfiIsRestoredAsItIs() throws {
    let uploaded =
      "{\"href\":\"OEBPS\\/text\\/part06.xhtml\",\"type\":\"application\\/xhtml+xml\","
      + "\"locations\":{\"progression\":0.4,\"position\":99,\"totalProgression\":0.4688}}"
    let progress = try epubProgressPull(
      GrimmoryEpubProgressDto(
        cfi: uploaded,
        href: "OEBPS/text/part06.xhtml",
        percentage: 46.9,
      ),
    )

    assertEquals(.CFI, progress.locatorType)
    assertEquals(uploaded, progress.cfi)
  }

  @Test
  func encodedHrefIsNotEncodedTwice() throws {
    assertEquals("OEBPS/text/%D0%93%201.xhtml", "OEBPS/text/%D0%93%201.xhtml".toEncodedEpubHref())
    assertEquals("text/a%25b.xhtml#n1", "text/a%b.xhtml#n1".toEncodedEpubHref())
  }

  @Test
  func epubProgressWithoutCfiSendsTheChapterAndItsProgress() throws {
    let body = try testEncode(
      GrimmoryProgressUpdate(
        bookId: "12",
        bookFileId: "99",
        bookType: "EPUB",
        positionData: nil,
        positionHref: "OEBPS/text/part06.xhtml",
        percent: 0.469,
        contentSourceProgressPercent: 40.0,
      ).toRequestDto(),
    )
    let fileProgress = try #require(testJSON(body)["fileProgress"])

    assertNil(fileProgress["positionData"])
    assertEquals("OEBPS/text/part06.xhtml", fileProgress["positionHref"]?.content)
    assertEquals(40.0, try #require(fileProgress["contentSourceProgressPercent"]).double, 0.0001)
  }

  private func epubProgressPull(_ progress: GrimmoryEpubProgressDto) throws -> ReadingProgress {
    try #require(
      GrimmoryBookDto(
        id: 12, libraryId: 4, primaryFile: GrimmoryBookFileDto(bookType: "EPUB", extension: "epub"),
        lastReadTime: "2026-10-20T10:00:00Z", epubProgress: progress
      ).toCatalogEntry(baseUrl: "https://grimmory.example")?.progress)
  }

  @Test
  func pdfProgressPullConvertsOneBasedRemotePageToZeroBasedLocalPage() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "PDF",
        extension: "pdf",
      ),
      lastReadTime: "2026-04-17T19:25:51Z",
      pdfProgress: GrimmoryPdfProgressDto(
        page: 5,
        percentage: 50,
      ),
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(.PDF, item.item.format)
    assertEquals(4, item.progress?.page)
    assertEquals(0.5, item.progress?.percent ?? 0.0, 0.0001)
  }

  @Test
  func cbxProgressPullConvertsOneBasedRemotePageToZeroBasedLocalPage() throws {
    let item = GrimmoryBookDto(
      id: 12,
      libraryId: 4,
      primaryFile: GrimmoryBookFileDto(
        bookType: "CBX",
        extension: "cbz",
      ),
      lastReadTime: "2026-04-17T19:25:51Z",
      cbxProgress: GrimmoryCbxProgressDto(
        page: 5,
        percentage: 25,
      ),
    ).toCatalogEntry(
      baseUrl: "https://grimmory.example",
    )

    guard let item else {
      Issue.record("Missing item")
      return
    }
    assertEquals(.CBZ, item.item.format)
    assertEquals(4, item.progress?.page)
    assertEquals(0.25, item.progress?.percent ?? 0.0, 0.0001)
    assertEquals(false, item.isExplicitUnreadReset)
  }

  @Test
  func mapsComicProgressWithoutBookFileIdToDeprecatedCbxPayload() throws {
    let request = try GrimmoryProgressUpdate(
      bookId: "12",
      bookFileId: nil,
      bookType: "CBX",
      positionData: "5",
      percent: 0.25,
    ).toRequestDto()

    assertNil(request.fileProgress)
    assertEquals(5, request.deprecatedCbxProgress?.page)
    assertEquals(25, request.deprecatedCbxProgress?.percentage)
  }
}
