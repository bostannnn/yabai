import Foundation
import Testing

@testable import DataGrimmory

private let magicFilter =
  #"{"type":"group","join":"and","rules":[{"field":"tags","operator":"includes_any","value":["Russia"]}]}"#
struct GrimmoryMagicShelvesApiTest {
  @Test("magic shelves keep their rules as a string, and one without an id is skipped")
  func magicShelvesKeepTheirRulesAsAStringAndOneWithoutAnIdIsSkipped() async throws {
    let http = HTTPFixture { _ in
      StubReply(
        try
          "[{\"id\":4,\"name\":\"Russian classics\",\"icon\":\"book\",\"iconType\":\"LUCIDE\",\"filterJson\":"
          + magicFilter.grimmoryWireJSON()
          + #", "isPublic":true},{"id":9,"name":"Short reads","filterJson":"{}","isPublic":false},{"name":"No id","filterJson":"{}"}]"#
      )
    }
    let shelves = try await http.magicShelves.getMagicShelves(accessToken: "token")
    #expect(
      shelves == [
        GrimmoryMagicShelfDto(
          id: 4, name: "Russian classics", icon: "book", iconType: "LUCIDE",
          filterJson: magicFilter, isPublic: true),
        GrimmoryMagicShelfDto(id: 9, name: "Short reads", filterJson: "{}", isPublic: false),
      ])
    expectRequest(http.requests.single(), "GET", "http://grimmory.example/api/magic-shelves")
  }
  @Test("a magic shelf's books come as ids, all at once")
  func aMagicShelfsBooksComeAsIdsAllAtOnce() async throws {
    let http = HTTPFixture { _ in StubReply("[12,40,7]") }
    #expect(
      try await http.magicShelves.getMagicShelfBookIds(accessToken: "token", shelfId: 4) == [
        12, 40, 7,
      ])
    expectRequest(
      http.requests.single(), "GET", "http://grimmory.example/api/v1/app/books/ids?magicShelfId=4")
  }
  @Test("a new shelf is sent without an id but with isPublic false and its rules as a string")
  func aNewShelfIsSentWithoutAnIdButWithIsPublicFalseAndItsRulesAsAString() async throws {
    let http = HTTPFixture { _ in
      StubReply(
        try #"{"id":11,"name":"Russian classics","filterJson":"# + magicFilter.grimmoryWireJSON()
          + #", "isPublic":false}"#)
    }
    let saved = try await http.magicShelves.saveMagicShelf(
      accessToken: "token",
      shelf: GrimmoryMagicShelfDto(name: "Russian classics", filterJson: magicFilter))
    let request = http.requests.single()
    expectRequest(
      request, "POST", "http://grimmory.example/api/magic-shelves",
      body: try #"{"name":"Russian classics","filterJson":"# + magicFilter.grimmoryWireJSON()
        + #","isPublic":false}"#)
    #expect(try testJSON(request.bodyText)["filterJson"]?.text == magicFilter)
    #expect(saved.id == 11)
  }
  @Test("an update sends the whole shelf back, its id, icon and isPublic included")
  func anUpdateSendsTheWholeShelfBackItsIdIconAndIsPublicIncluded() async throws {
    let shelf = GrimmoryMagicShelfDto(
      id: 4, name: "Russian classics", icon: "book", iconType: "LUCIDE", filterJson: magicFilter,
      isPublic: true)
    let http = HTTPFixture { _ in
      StubReply(#"{"id":4,"name":"Russian classics","filterJson":"{}","isPublic":true}"#)
    }
    _ = try await http.magicShelves.saveMagicShelf(accessToken: "token", shelf: shelf)
    expectRequest(
      http.requests.single(), "POST", "http://grimmory.example/api/magic-shelves",
      body: try
        #"{"id":4,"name":"Russian classics","icon":"book","iconType":"LUCIDE","filterJson":"#
        + magicFilter.grimmoryWireJSON() + #","isPublic":true}"#)
  }
  @Test("a refused save carries the server's message")
  func aRefusedSaveCarriesTheServersMessage() async throws {
    let http = HTTPFixture { _ in
      StubReply(
        #"{"status":400,"message":"A shelf with the same name already exists for this user."}"#,
        status: 400)
    }
    do {
      _ = try await http.magicShelves.saveMagicShelf(
        accessToken: "token",
        shelf: GrimmoryMagicShelfDto(name: "Russian classics", filterJson: magicFilter))
      Issue.record("Expected refusal")
    } catch let error as GrimmoryError {
      #expect(error.message == "A shelf with the same name already exists for this user.")
    }
  }
  @Test("someone else's shelf is refused with the server's message")
  func someoneElsesShelfIsRefusedWithTheServersMessage() async throws {
    let http = HTTPFixture { _ in
      StubReply(#"{"message":"An unexpected error occurred."}"#, status: 500)
    }
    do {
      _ = try await http.magicShelves.saveMagicShelf(
        accessToken: "token",
        shelf: GrimmoryMagicShelfDto(id: 9, name: "Theirs", filterJson: magicFilter))
      Issue.record("Expected refusal")
    } catch let error as GrimmoryError { #expect(error.message == "An unexpected error occurred.") }
  }
  @Test("deleting names the shelf in the path")
  func deletingNamesTheShelfInThePath() async throws {
    let http = HTTPFixture { _ in StubReply("", status: 204) }
    try await http.magicShelves.deleteMagicShelf(accessToken: "token", shelfId: 4)
    expectRequest(http.requests.single(), "DELETE", "http://grimmory.example/api/magic-shelves/4")
  }
  @Test("an expired token says so, so the caller can refresh it")
  func anExpiredTokenSaysSoSoTheCallerCanRefreshIt() async throws {
    let http = HTTPFixture { _ in StubReply("{}", status: 401) }
    await #expect(throws: GrimmoryUnauthorizedException.self) {
      _ = try await http.magicShelves.getMagicShelves(accessToken: "token")
    }
  }
}
