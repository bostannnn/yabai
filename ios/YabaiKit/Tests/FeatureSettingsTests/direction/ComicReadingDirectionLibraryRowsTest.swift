import CoreModel
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureSettings

struct ComicReadingDirectionLibraryRowsTest {
  @Test("available libraries build direction rows")
  func test1() {
    let id = SourceType.KAVITA.remoteLibraryId("k-empty")
    let rows = buildComicReadingDirectionLibraryRows(
      availableLibraries: [library(.KAVITA, "k-empty", "Empty Comics", .COMICS)],
      preferences: ComicReadingDirectionPreferences(libraryDirectionsById: [id: .rtl]),
      sourceType: .KAVITA)
    #expect(
      rows == [
        ReadingDirectionLibraryUiState(libraryId: id, title: "Empty Comics", direction: .rtl)
      ])
  }
  @Test("non comic available libraries still create direction rows")
  func test2() {
    let rows = buildComicReadingDirectionLibraryRows(
      availableLibraries: [library(.KAVITA, "k-books", "Books", .BOOKS)],
      preferences: ComicReadingDirectionPreferences(), sourceType: .KAVITA)
    #expect(
      rows == [
        ReadingDirectionLibraryUiState(
          libraryId: SourceType.KAVITA.remoteLibraryId("k-books"), title: "Books", direction: .ltr)
      ])
  }
  @Test("empty available libraries do not fall back to stale rows")
  func test3() {
    #expect(
      buildComicReadingDirectionLibraryRows(
        availableLibraries: [], preferences: ComicReadingDirectionPreferences(), sourceType: .KAVITA
      ).isEmpty)
  }
  @Test("rows are limited to the requested source")
  func test4() {
    let rows = buildComicReadingDirectionLibraryRows(
      availableLibraries: [
        library(.KAVITA, "k-comics", "Kavita Comics", .COMICS),
        library(.GRIMMORY, "s-comics", "Grimmory Comics", .COMICS),
      ], preferences: ComicReadingDirectionPreferences(), sourceType: .KAVITA)
    #expect(
      rows == [
        ReadingDirectionLibraryUiState(
          libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), title: "Kavita Comics",
          direction: .ltr)
      ])
  }
  @Test("rows include mixed library types for the same source")
  func test5() {
    let rows = buildComicReadingDirectionLibraryRows(
      availableLibraries: [
        library(.KAVITA, "k-books", "Books", .BOOKS), library(.KAVITA, "k-manga", "Manga", .COMICS),
      ],
      preferences: ComicReadingDirectionPreferences(libraryDirectionsById: [
        SourceType.KAVITA.remoteLibraryId("k-manga"): .rtl
      ]), sourceType: .KAVITA)
    #expect(
      rows == [
        ReadingDirectionLibraryUiState(
          libraryId: SourceType.KAVITA.remoteLibraryId("k-books"), title: "Books", direction: .ltr),
        ReadingDirectionLibraryUiState(
          libraryId: SourceType.KAVITA.remoteLibraryId("k-manga"), title: "Manga", direction: .rtl),
      ])
  }
}

private func library(
  _ sourceType: SourceType, _ remoteId: String, _ title: String, _ contentType: LibraryContentType
) -> Library {
  Library(
    id: sourceType.remoteLibraryId(remoteId), sourceType: sourceType, title: title,
    remoteId: remoteId, contentType: contentType)
}
