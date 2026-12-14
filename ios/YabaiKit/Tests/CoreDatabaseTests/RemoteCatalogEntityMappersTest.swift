import CoreModel
import Foundation
import GRDB
import Testing

@testable import CoreDatabase

struct RemoteCatalogEntityMappersTest {
  @Test("maps library domain model through entity")
  func test1() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    _ = database

    let library = Library(
      id: SourceType.GRIMMORY.remoteLibraryId("g-books"), sourceType: SourceType.GRIMMORY,
      title: "Books", remoteId: "g-books", contentType: LibraryContentType.BOOKS)

    expectEqual(library, library.toEntity().toDomainOrNull())

  }
  @Test("maps readable item domain model through entity")
  func test2() async throws {
    let database = try UnifiedReaderDatabaseFactory.inMemory()
    _ = database

    let item = ReadableItem(
      id: SourceType.GRIMMORY.remoteItemId("book-1"), sourceType: SourceType.GRIMMORY,
      libraryId: SourceType.GRIMMORY.remoteLibraryId("g-books"), remoteId: "book-1",
      title: "Book 1", format: FormatType.EPUB, kind: ReadableItemKind.BOOK, pageCount: 300,
      coverUrl: "https://grimmory.example/api/v1/media/book/1/thumbnail",
      description: "Description", addedAtEpochMillis: 1_775_046_600_000,
      bookMetadata: BookMetadata(
        author: "Author", authors: ["Author", "Co-Author"], seriesName: "Earthsea",
        publishers: ["Parnassus"], genres: ["Fantasy"], tags: ["Wizard"], languages: ["English"],
        moods: ["Adventurous", "Reflective"]),
      comicMetadata: ComicMetadata(
        series: "Saga", issueTitle: "Opening Shot", writers: ["Brian K. Vaughan"],
        pencillers: ["Fiona Staples"], publishers: ["Image"], genres: ["Sci-Fi"],
        tags: ["Space Opera"], languages: ["English"]))

    expectEqual(item, item.toEntity(updatedAtEpochMillis: 1_775_046_600_000).toDomainOrNull())

  }
}
