import CoreModel
import Testing

@testable import DataGrimmory

struct GrimmoryCatalogMetadataEnrichmentTest {
  @Test("journal metadata enrichment limits detail request attempts")
  func journalMetadataEnrichmentLimitsDetailRequestAttempts() async throws {
    let entries = (0..<300).map { index in
      GrimmoryBookCatalogEntry(
        item: ReadableItem(
          id: "grimmory:item:book-\(index)", sourceType: .GRIMMORY, libraryId: "grimmory:library:1",
          remoteId: "book-\(index)", title: "Book book-\(index)", format: .EPUB, kind: .BOOK),
        progress: nil, personalRating: 8)
    }
    let api = RecordingGrimmoryApi()
    let enriched = try await enrichGrimmoryJournalCatalogMetadata(
      api: api, accessToken: "token", entries: entries)
    #expect(enriched == entries)
    #expect(await api.detailBookRequests == (0..<256).map { "book-\($0)" })
  }
}
private actor RecordingGrimmoryApi: GrimmoryApi {
  var detailBookRequests: [String] = []
  func login(username: String, password: String) async throws -> GrimmorySession {
    throw GrimmoryError("Unused")
  }
  func getLibraries(accessToken: String) async throws -> [Library] { throw GrimmoryError("Unused") }
  func getBooks(accessToken: String, libraryId: String) async throws -> [ReadableItem] {
    throw GrimmoryError("Unused")
  }
  func getBookEntry(accessToken: String, bookId: String) async throws -> GrimmoryBookCatalogEntry? {
    detailBookRequests.append(bookId)
    return nil
  }
  nonisolated func bookContentUrl(bookId: String, bookType: String?) -> String { "" }
  nonisolated func bookCoverUrl(bookId: String) -> String { "" }
}
