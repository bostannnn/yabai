import Foundation
import Testing

@testable import DataKavita

struct KavitaListsApiTest {
  @Test("want to read takes series ids as numbers, each once") func wantToRead() async throws {
    let http = HTTPFixture()
    try await http.lists.addToWantToRead(accessToken: "token", seriesIds: ["7", "7", "9"])
    try await http.lists.removeFromWantToRead(accessToken: "token", seriesIds: ["9"])
    expectRequest(
      http.requests[0], "POST", "http://kavita.example/api/want-to-read/add-series",
      body: #"{"seriesIds":[7,9]}"#)
    expectRequest(
      http.requests[1], "POST", "http://kavita.example/api/want-to-read/remove-series",
      body: #"{"seriesIds":[9]}"#)
  }
  @Test("nothing is sent without a series") func empty() async throws {
    let http = HTTPFixture()
    try await http.lists.addToWantToRead(accessToken: "token", seriesIds: ["not-a-number"])
    #expect(http.requests.isEmpty)
  }
  @Test("reading lists say whose they are and their years, and their issues come in order")
  func lists() async throws {
    let http = HTTPFixture { request in
      request.url?.path == "/api/ReadingList/lists"
        ? StubReply(
          #"[{"id":4,"title":"Eclipse War","itemCount":22,"promoted":true,"ownerUserName":"admin","coverImage":"x","startingYear":2019,"endingYear":2020},{"id":5,"title":"Ashfall","itemCount":3,"startingYear":0,"endingYear":0},{"title":"no id"}]"#
        )
        : StubReply(#"[{"id":31,"order":1,"chapterId":700},{"id":30,"order":0,"chapterId":699}]"#)
    }
    let lists = try await http.lists.getReadingLists(accessToken: "token")
    #expect(
      lists == [
        KavitaReadingList(
          id: "4", title: "Eclipse War", itemCount: 22, promoted: true, ownerUserName: "admin",
          startingYear: 2019, endingYear: 2020),
        KavitaReadingList(
          id: "5", title: "Ashfall", itemCount: 3, promoted: false, ownerUserName: nil),
      ])
    let entries = try await http.lists.getReadingListEntries(
      accessToken: "token", readingListId: "4")
    #expect(entries.map(\.chapterId) == ["699", "700"])
    expectRequest(
      http.requests[0], "POST",
      "http://kavita.example/api/ReadingList/lists?PageNumber=0&PageSize=10000&includePromoted=true&sortByLastModified=false"
    )
    expectRequest(
      http.requests[1], "GET", "http://kavita.example/api/ReadingList/items?readingListId=4")
  }
  @Test("renaming sends back everything else the list keeps") func rename() async throws {
    let http = HTTPFixture { request in
      request.url?.path == "/api/ReadingList/update"
        ? StubReply("{}")
        : StubReply(
          #"{"id":4,"title":"Old","summary":"Story arc","promoted":true,"coverImageLocked":true,"startingYear":2016,"tags":[{"id":1,"title":"Events"}]}"#
        )
    }
    try await http.lists.renameReadingList(
      accessToken: "token", readingListId: "4", title: "Eclipse War")
    expectRequest(http.requests[0], "GET", "http://kavita.example/api/ReadingList?readingListId=4")
    expectRequest(
      http.requests[1], "POST", "http://kavita.example/api/ReadingList/update",
      body:
        #"{"readingListId":4,"title":"Eclipse War","summary":"Story arc","promoted":true,"coverImageLocked":true,"startingMonth":0,"startingYear":2016,"endingMonth":0,"endingYear":0,"tags":["Events"]}"#
    )
  }
  @Test("moving and removing name the list's own id for the issue") func positions() async throws {
    let http = HTTPFixture()
    try await http.lists.moveReadingListEntry(
      accessToken: "token", readingListId: "4", entryId: "31", fromPosition: 5, toPosition: 0)
    try await http.lists.removeReadingListEntry(
      accessToken: "token", readingListId: "4", entryId: "30")
    expectRequest(
      http.requests[0], "POST", "http://kavita.example/api/ReadingList/update-position",
      body: #"{"readingListId":4,"readingListItemId":31,"fromPosition":5,"toPosition":0}"#)
    expectRequest(
      http.requests[1], "POST", "http://kavita.example/api/ReadingList/delete-item",
      body: #"{"readingListId":4,"readingListItemId":30,"fromPosition":0,"toPosition":0}"#)
  }
}
