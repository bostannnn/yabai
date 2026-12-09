import CoreModel
import CoreNetwork
import Foundation
import Synchronization
import Testing

@testable import DataGrimmory

struct GrimmoryPlatformTests {
  @Test func loginAndRefreshUseStrictObjectsAndNeverBearerHeaders() async throws {
    let http = HTTPFixture { _ in
      StubReply(#"{"access_token":"access","refresh_token":"refresh","isDefaultPassword":true}"#)
    }
    let expected = GrimmorySession(
      accessToken: "access", refreshToken: "refresh", isDefaultPassword: true)
    #expect(try await http.api.login(username: "reader", password: "secret") == expected)
    #expect(try await http.api.refreshSession(refreshToken: "old") == expected)
    expectRequest(
      http.requests[0], "POST", "http://grimmory.example/api/v1/auth/login",
      body: #"{"username":"reader","password":"secret"}"#, token: nil)
    expectRequest(
      http.requests[1], "POST", "http://grimmory.example/api/v1/auth/refresh",
      body: #"{"refreshToken":"old"}"#, token: nil)
    let invalid = HTTPFixture { _ in StubReply("{accessToken:access,refreshToken:refresh}") }
    await #expect(throws: (any Error).self) {
      _ = try await invalid.api.login(username: "r", password: "s")
    }
    let refused = HTTPFixture { _ in StubReply(#"{"detail":"Wrong password"}"#, status: 401) }
    do {
      _ = try await refused.api.login(username: "r", password: "s")
      Issue.record("Expected refusal")
    } catch let error as GrimmoryError { #expect(error.message == "Wrong password") }
  }
  @Test func catalogRequestsKeepDescriptionFlagsAndPaths() async throws {
    let book =
      #"{"id":12,"libraryId":4,"primaryFile":{"bookType":"EPUB"},"metadata":{"description":"About the book"}}"#
    let http = HTTPFixture { request in
      if request.url?.path == "/api/v1/libraries" {
        return StubReply(#"[{"id":4,"name":"Books"},{}]"#)
      }
      if request.url?.path == "/api/v1/books/12" { return StubReply(book) }
      return StubReply("[" + book + "]")
    }
    #expect(try await http.api.getLibraries(accessToken: "token").count == 1)
    #expect(
      try await http.api.getBooks(accessToken: "token", libraryId: "4").map(\.remoteId) == ["12"])
    #expect(try await http.api.getAllBookEntries(accessToken: "token").count == 1)
    #expect(
      try await http.api.getBookEntry(accessToken: "token", bookId: "12")?.item.remoteId == "12")
    #expect(
      try await http.api.getBookDescription(accessToken: "token", bookId: "12") == "About the book")
    for (request, path) in zip(
      http.requests,
      [
        "/api/v1/libraries", "/api/v1/libraries/4/book",
        "/api/v1/books?withDescription=true&stripForListView=true",
        "/api/v1/books/12?withDescription=false", "/api/v1/books/12?withDescription=true",
      ])
    {
      expectRequest(request, "GET", "http://grimmory.example" + path)
    }
  }
  @Test func ratingFallbackKeepsUnclampedValueAndProgressUsesExplicitClear() async throws {
    let http = HTTPFixture { _ in StubReply("[]") }
    let rating = try await http.api.updatePersonalRating(
      accessToken: "token", bookId: "12", rating: 20)
    #expect(rating == GrimmoryPersonalRatingResponseDto(bookId: 12, personalRating: 20))
    #expect(try await http.api.resetPersonalRating(accessToken: "token", bookId: "12") == nil)
    try await http.api.resetBookProgress(accessToken: "token", bookId: "12")
    try await http.api.updateProgress(
      accessToken: "token",
      progress: GrimmoryProgressUpdate(
        bookId: "12", bookFileId: nil, bookType: "PDF", positionData: "1", percent: 0,
        clearsFinishedState: true))
    expectRequest(
      http.requests[0], "PUT", "http://grimmory.example/api/v1/books/personal-rating",
      body: #"{"ids":[12],"rating":10}"#)
    expectRequest(
      http.requests[1], "POST", "http://grimmory.example/api/v1/books/reset-personal-rating",
      body: "[12]")
    expectRequest(
      http.requests[2], "POST", "http://grimmory.example/api/v1/books/reset-progress?type=BOOKLORE",
      body: "[12]")
    expectRequest(
      http.requests[3], "POST", "http://grimmory.example/api/v1/books/progress",
      body: #"{"bookId":12,"pdfProgress":{"page":1,"percentage":0.0},"dateFinished":null}"#)
  }
  @Test func notesExportAndSessionRequestsKeepFieldsAndQueryValues() async throws {
    let http = HTTPFixture { request in
      if request.url?.path == "/api/v2/book-notes/book/12"
        || request.url?.path == "/api/v1/notebook/export"
      {
        return StubReply("[]")
      }
      return StubReply(#"{"id":7}"#)
    }
    #expect(try await http.api.getBookNotesV2(accessToken: "token", bookId: "12").isEmpty)
    #expect(
      try await http.api.getNotebookEntriesExport(
        accessToken: "token", types: ["NOTE", "HIGHLIGHT"], search: "a + & б", sort: "asc"
      ).isEmpty)
    let note = try await http.api.createBookNoteV2(
      accessToken: "token", bookId: "12", cfi: "cfi", noteContent: "note", chapterTitle: "chapter",
      selectedText: "selected", color: "yellow")
    #expect(note.id == 7)
    _ = try await http.api.updateBookNoteV2(
      accessToken: "token", noteId: "7", noteContent: "new", chapterTitle: "chapter")
    try await http.api.deleteBookNoteV2(accessToken: "token", noteId: "7")
    try await http.api.createReadingSession(
      accessToken: "token",
      session: GrimmoryReadingSessionRequest(
        bookId: 12, bookType: nil, startTime: "start", endTime: "end", durationSeconds: 30,
        durationFormatted: nil, startProgress: nil, endProgress: nil, progressDelta: nil,
        startLocation: nil, endLocation: nil))
    expectRequest(http.requests[0], "GET", "http://grimmory.example/api/v2/book-notes/book/12")
    expectRequest(
      http.requests[1], "GET",
      "http://grimmory.example/api/v1/notebook/export?types=NOTE&types=HIGHLIGHT&search=a%20%2B%20%26%20%D0%B1&sort=asc"
    )
    expectRequest(
      http.requests[2], "POST", "http://grimmory.example/api/v2/book-notes",
      body:
        #"{"bookId":12,"cfi":"cfi","selectedText":"selected","noteContent":"note","color":"yellow","chapterTitle":"chapter"}"#
    )
    expectRequest(
      http.requests[3], "PUT", "http://grimmory.example/api/v2/book-notes/7",
      body: #"{"noteContent":"new","chapterTitle":"chapter"}"#)
    expectRequest(http.requests[4], "DELETE", "http://grimmory.example/api/v2/book-notes/7")
    expectRequest(
      http.requests[5], "POST", "http://grimmory.example/api/v1/reading-sessions",
      body: #"{"bookId":12,"startTime":"start","endTime":"end","durationSeconds":30}"#)
  }
  @Test func sessionPaginationStopsOnRepeatedPagesAndHonorsBothBounds() async throws {
    let repeated = HTTPFixture { _ in StubReply(#"{"content":[{"id":1}],"totalPages":100}"#) }
    #expect(
      try await repeated.api.getReadingSessionsForBook(
        accessToken: "token", bookId: "12", pageSize: 0
      ).count == 1)
    #expect(repeated.requests.map { $0.query("size") } == ["1", "1"])
    #expect(repeated.requests.map { $0.query("page") } == ["0", "1"])
    let fallback = HTTPFixture { r in
      StubReply(#"{"content":[{"id":"# + (r.query("page") ?? "0") + "}]}")
    }
    #expect(
      try await fallback.api.getReadingSessionsForBook(
        accessToken: "token", bookId: "12", pageSize: 1
      ).count == 10)
    let bounded = HTTPFixture { r in
      StubReply(#"{"content":[{"id":"# + (r.query("page") ?? "0") + #"}],"totalPages":2000}"#)
    }
    #expect(
      try await bounded.api.getReadingSessionsForBook(
        accessToken: "token", bookId: "12", pageSize: 200
      ).count == 1000)
    #expect(bounded.requests.count == 1000)
    #expect(bounded.requests.allSatisfy { $0.query("size") == "100" })
    let array = HTTPFixture { _ in StubReply("[{\"id\":1},{\"id\":2}]") }
    #expect(
      try await array.api.getReadingSessionsForBook(accessToken: "token", bookId: "12", pageSize: 1)
        .count == 2)
    #expect(array.requests.count == 1)
    let last = HTTPFixture { _ in StubReply(#"{"content":[{"id":1}],"totalPages":100,"last":true}"#)
    }
    #expect(
      try await last.api.getReadingSessionsForBook(accessToken: "token", bookId: "12", pageSize: 1)
        .count == 1)
    #expect(last.requests.count == 1)
  }
  @Test func contentStreamsToFileAndCoverTokenStaysOnServerOrigin() async throws {
    let payload = String(repeating: "book", count: 8192)
    let http = HTTPFixture { _ in StubReply(payload) }
    let destination = FileManager.default.temporaryDirectory.appendingPathComponent(
      UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("old".utf8).write(to: destination)
    try await http.api.downloadBookContent(
      accessToken: "token", bookId: "12", destination: destination, bookType: "EPUB")
    #expect(try Data(contentsOf: destination) == Data(payload.utf8))
    expectRequest(
      http.requests[0], "GET", "http://grimmory.example/api/v1/books/12/content?bookType=EPUB")
    #expect(
      try await http.api.downloadBookCover(
        accessToken: "a+b &", bookId: "12",
        coverUrl: "http://grimmory.example/api/v1/media/book/12/cover?v=3") == Data(payload.utf8))
    expectRequest(
      http.requests[1], "GET",
      "http://grimmory.example/api/v1/media/book/12/cover?v=3&token=a%2Bb%20%26", token: nil)
    for candidate in [
      "https://evil.example/cover", "https://grimmory.example/cover",
      "http://grimmory.example:81/cover", "/relative", "bad", "",
    ] {
      _ = try await http.api.downloadBookCover(
        accessToken: "token", bookId: "12", coverUrl: candidate)
      expectRequest(
        http.requests.last!, "GET",
        "http://grimmory.example/api/v1/media/book/12/cover?token=token", token: nil)
    }
  }
  @Test func shelfFallbacksAndResponseTreeRetainOrderAndNumberLexemes() async throws {
    let http = HTTPFixture { request in
      switch request.url?.path {
      case "/api/v1/users/me": StubReply(#"{"id":1}"#)
      case "/api/magic-shelves": StubReply(#"[{"id":9,"filterJson":{"z":1.0,"a":1e2,"b":[2.00]}}]"#)
      default: StubReply("{}")
      }
    }
    #expect(try await http.shelves.getCurrentUserId(accessToken: "token") == "1")
    let original = GrimmoryShelf(id: "3", name: "Old", icon: "book", ownerUserId: "1", bookCount: 7)
    #expect(
      try await http.shelves.renameShelf(accessToken: "token", shelf: original, name: "New")
        == original.copy { $0.name = "New" })
    await #expect(throws: GrimmoryError.self) {
      _ = try await http.shelves.createShelf(accessToken: "token", name: "New")
    }
    #expect(
      try await http.magicShelves.getMagicShelves(accessToken: "token").single().filterJson
        == #"{"z":1.0,"a":1e2,"b":[2.00]}"#)
  }
  @Test func floatingRequestNumbersUseKotlinPresentation() throws {
    #expect(try Float(0.0001).grimmoryWireJSON() == "1.0E-4")
    #expect(try Float(0.001).grimmoryWireJSON() == "0.001")
    #expect(try Float(10_000_000).grimmoryWireJSON() == "1.0E7")
    #expect(try Float(-0.0).grimmoryWireJSON() == "-0.0")
    #expect(try Float(46.9).grimmoryWireJSON() == "46.9")
    #expect(throws: GrimmoryError.self) { try Float.infinity.grimmoryWireJSON() }
  }
  @Test func unknownFixtureFunctionIsRejected() {
    #expect(throws: FixtureFailure.self) { try fixtureHandler("unknown", in: [:]) }
  }
  @Test func literalStringIdentityAndRootCaseFacetsArePreserved() {
    let a = GrimmoryLibraryDto(id: 1, name: "é")
    let b = GrimmoryLibraryDto(id: 1, name: "e\u{301}")
    #expect(a != b)
    #expect(Set([a, b]).count == 2)
    let book = GrimmoryBookDto(
      id: 1, libraryId: 2, primaryFile: GrimmoryBookFileDto(bookType: "EPUB"),
      metadata: GrimmoryBookMetadataDto(authors: ["ΟΣ", "ος", "é", "e\u{301}"]))
    #expect(
      book.toDomain(baseUrl: "http://books")?.bookMetadata?.authors == ["ΟΣ", "é", "e\u{301}"])
  }
}
