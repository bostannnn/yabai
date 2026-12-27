import CoreDatabase
import CoreModel
import DataGrimmory
import DataKavita
import FeatureJournal
import Foundation
import Synchronization
import Testing

// Run the local edit after the client sends its review but before it sees the response.
private final class JournalUploadStub: URLProtocol, @unchecked Sendable {
  static let edit = Mutex<(@Sendable () async throws -> Void)?>(nil)
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func stopLoading() {}
  override func startLoading() {
    Task { @Sendable [self] in
      do {
        let url = try #require(request.url)
        let body: String
        switch url.path {
        case "/api/Reader/chapter-info": body = #"{"seriesId":7}"#
        case "/api/v1/books/personal-rating": body = "[]"
        case "/api/Review/chapter", "/api/v2/book-notes/9":
          let edit = Self.edit.withLock { action in
            defer { action = nil }
            return action
          }
          try await edit?()
          body = #"{"id":9}"#
        default: body = "{}"
        }
        let response = try #require(HTTPURLResponse(
          url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"]))
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
      } catch { client?.urlProtocol(self, didFailWithError: error) }
    }
  }
}

struct JournalUploadRaceTests {
  @Test func editDuringUploadSurvivesPullAndRetries() async throws {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [JournalUploadStub.self]
    let session = URLSession(configuration: config)
    defer { session.invalidateAndCancel(); JournalUploadStub.edit.withLock { $0 = nil } }
    let base = "https://journal.invalid"
    for source in [SourceType.KAVITA, .GRIMMORY] {
      let db = try UnifiedReaderDatabaseFactory.inMemory()
      let dao = JournalDao(database: db)
      let repo = RoomJournalRepository(
        journalDao: dao, remoteCatalogDao: RemoteCatalogDao(database: db), nowEpochMillis: { 100 })
      let item = ReadableItem(
        id: "book", sourceType: source, libraryId: "lib", remoteId: "42", title: "Test", format: .EPUB)
      let original = item.toJournalEntry(
        rating: 5, reviewText: "old", reviewedAtEpochMillis: 100, updatedAtEpochMillis: 100
      ).copy {
        $0.remoteReviewNoteId = "9"
        $0.syncState = .DIRTY
      }
      try await dao.insertJournalEntry(entry: original.toEntity())
      JournalUploadStub.edit.withLock { action in
        action = { try await repo.saveJournalEntry(item: item, rating: 5, reviewText: "new") }
      }
      func push() async throws {
        let failures: [any Error]
        if source == .KAVITA {
          failures = try await pushDirtyKavitaJournalEntries(
            api: KtorKavitaApi(httpClient: session, baseUrl: base), accessToken: "test",
            entries: [item], journalRepository: repo, itemsAreWholeCatalog: true)
        } else {
          failures = try await pushDirtyGrimmoryJournalEntries(
            api: KtorGrimmoryApi(httpClient: session, baseUrl: base), accessToken: "test",
            entries: [item], journalRepository: repo)
        }
        try #require(failures.isEmpty)
      }
      try await push()
      let edited = try #require(try await dao.getJournalEntry(itemId: item.id))
      #expect(edited.reviewText == "new")
      #expect(edited.syncState == "DIRTY")
      try await repo.replaceCleanSourceJournalCache(sourceType: source, events: [], entries: [original])
      let waiting = try await repo.getDirtyJournalEntriesForSource(sourceType: source)
      #expect(waiting.first?.reviewText == "new")
      try await push()
      let sent = try #require(try await dao.getJournalEntry(itemId: item.id))
      #expect(sent.reviewText == "new")
      #expect(sent.syncState == "CLEAN")
    }
  }
}
