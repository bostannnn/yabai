import Foundation
import Testing

@testable import DataGrimmory

struct GrimmoryShelvesApiTest {
  @Test("shelves keep their owner, sort and count and skip one without an id")
  func shelvesKeepTheirOwnerSortAndCountAndSkipOneWithoutAnId() async throws {
    let http = HTTPFixture { _ in
      StubReply(
        #"[{"id":3,"name":"Book club","icon":"book","iconType":"LUCIDE","sort":{"field":"title","direction":"ASCENDING"},"userId":1,"publicShelf":false,"bookCount":5},{"id":9,"name":" ","userId":2,"publicShelf":true},{"name":"No id"}]"#
      )
    }
    let shelves = try await http.shelves.getShelves(accessToken: "token")
    #expect(
      shelves == [
        GrimmoryShelf(
          id: "3", name: "Book club", icon: "book", iconType: "LUCIDE", sortField: "title",
          ownerUserId: "1", isPublic: false, bookCount: 5),
        GrimmoryShelf(id: "9", name: "Shelf 9", ownerUserId: "2", isPublic: true),
      ])
    expectRequest(http.requests.single(), "GET", "http://grimmory.example/api/v1/shelves")
  }
  @Test("a shelf's books are read for their ids only")
  func aShelfsBooksAreReadForTheirIdsOnly() async throws {
    let http = HTTPFixture { _ in
      StubReply(#"[{"id":12,"title":"A","metadata":{"title":"A"}},{"id":40},{"title":"no id"}]"#)
    }
    #expect(
      try await http.shelves.getShelfBookIds(accessToken: "token", shelfId: "3") == ["12", "40"])
    expectRequest(http.requests.single(), "GET", "http://grimmory.example/api/v1/shelves/3/books")
  }
  @Test("moving books sends both shelf sets even when one is empty")
  func movingBooksSendsBothShelfSetsEvenWhenOneIsEmpty() async throws {
    let http = HTTPFixture { _ in StubReply("[]") }
    try await http.shelves.setBookShelves(
      accessToken: "token", bookIds: ["12", "40"], assignShelfIds: ["3"])
    expectRequest(
      http.requests.single(), "POST", "http://grimmory.example/api/v1/books/shelves",
      body: #"{"bookIds":[12,40],"shelvesToAssign":[3],"shelvesToUnassign":[]}"#)
  }
  @Test("renaming keeps the shelf's icon and whether it is public")
  func renamingKeepsTheShelfsIconAndWhetherItIsPublic() async throws {
    let shelf = GrimmoryShelf(
      id: "3", name: "Book club", icon: "book", iconType: "LUCIDE", isPublic: true)
    let http = HTTPFixture { _ in
      StubReply(
        #"{"id":3,"name":"Reading club","icon":"book","iconType":"LUCIDE","publicShelf":true}"#)
    }
    let renamed = try await http.shelves.renameShelf(
      accessToken: "token", shelf: shelf, name: "Reading club")
    expectRequest(
      http.requests.single(), "PUT", "http://grimmory.example/api/v1/shelves/3",
      body: #"{"name":"Reading club","icon":"book","iconType":"LUCIDE","publicShelf":true}"#)
    #expect(renamed.name == "Reading club")
  }
  @Test("a refused change carries the server's message")
  func aRefusedChangeCarriesTheServersMessage() async throws {
    let http = HTTPFixture { _ in
      StubReply(#"{"message":"Shelf already exists: Book club"}"#, status: 400)
    }
    do {
      _ = try await http.shelves.createShelf(accessToken: "token", name: "Book club")
      Issue.record("Expected refusal")
    } catch let error as GrimmoryError {
      #expect(error.message == "Shelf already exists: Book club")
    }
  }
  @Test("an expired token says so, so the caller can refresh it")
  func anExpiredTokenSaysSoSoTheCallerCanRefreshIt() async throws {
    let http = HTTPFixture { _ in StubReply("{}", status: 401) }
    await #expect(throws: GrimmoryUnauthorizedException.self) {
      try await http.shelves.deleteShelf(accessToken: "token", shelfId: "3")
    }
  }
}
