import Foundation
import Testing

@testable import DataKavita

struct KavitaCollectionsApiTest {
  let collection = KavitaCollection(
    id: "5", title: "Space operas", summary: nil, promoted: true, coverImageLocked: true,
    itemCount: 3, ownerUserName: "admin")
  @Test("collections say whose they are and which come from Kavita+") func collections()
    async throws
  {
    let http = HTTPFixture { _ in
      StubReply(
        #"[{"id":5,"title":"Space operas","summary":"Big ships","promoted":true,"coverImageLocked":false,"itemCount":3,"owner":"admin","source":0,"coverImage":"x","ageRating":0},{"id":6,"title":"Seasonal","promoted":false,"itemCount":40,"owner":"bob","source":2},{"id":7,"title":" "},{"title":"no id"}]"#
      )
    }
    let collections = try await http.lists.getCollections(accessToken: "token")
    #expect(
      collections == [
        KavitaCollection(
          id: "5", title: "Space operas", summary: "Big ships", promoted: true,
          coverImageLocked: false, itemCount: 3, ownerUserName: "admin"),
        KavitaCollection(
          id: "6", title: "Seasonal", itemCount: 40, ownerUserName: "bob", isFromKavitaPlus: true),
        KavitaCollection(id: "7", title: "Collection 7"),
      ])
    expectRequest(
      http.requests.single(), "GET", "http://kavita.example/api/Collection?ownedOnly=false")
  }
  @Test("a collection's series come with their library, every one at once") func series()
    async throws
  {
    let http = HTTPFixture { _ in
      StubReply(
        #"[{"id":12,"name":"Expanse","libraryId":1,"genres":[{"id":1,"title":"SF"}]},{"id":40,"libraryId":3},{"id":41},{"name":"no id","libraryId":1}]"#
      )
    }
    let series = try await http.lists.getCollectionSeries(accessToken: "token", collectionId: "5")
    #expect(
      series == [
        KavitaCollectionSeries(seriesId: "12", libraryId: "1"),
        KavitaCollectionSeries(seriesId: "40", libraryId: "3"),
      ])
    expectRequest(
      http.requests.single(), "GET",
      "http://kavita.example/api/Series/series-by-collection?collectionId=5")
  }
  @Test("renaming sends back the summary, cover lock and promotion as read") func rename()
    async throws
  {
    let text = HTTPFixture { _ in StubReply("Collection updated successfully") }
    try await text.lists.renameCollection(
      accessToken: "token", collection: collection, title: "Space opera")
    let json = HTTPFixture { _ in StubReply(#"{"success":true}"#) }
    try await json.lists.renameCollection(
      accessToken: "token",
      collection: collection.copy {
        $0.summary = "Big ships"
        $0.promoted = false
        $0.coverImageLocked = false
      }, title: "Space opera")
    expectRequest(
      text.requests.single(), "POST", "http://kavita.example/api/Collection/update",
      body: #"{"id":5,"title":"Space opera","summary":"","coverImageLocked":true,"promoted":true}"#)
    expectRequest(
      json.requests.single(), "POST", "http://kavita.example/api/Collection/update",
      body:
        #"{"id":5,"title":"Space opera","summary":"Big ships","coverImageLocked":false,"promoted":false}"#
    )
  }
  @Test("a refused rename carries Kavita's text") func refusal() async throws {
    let http = HTTPFixture { _ in
      StubReply("A collection with this name already exists", status: 400)
    }
    await #expect(
      throws: KavitaError(
        "Kavita request failed (400 Bad Request): A collection with this name already exists")
    ) {
      try await http.lists.renameCollection(
        accessToken: "token", collection: collection, title: "Taken")
    }
  }
  @Test("taking series out sends the collection with the series ids") func remove() async throws {
    let http = HTTPFixture()
    try await http.lists.removeSeriesFromCollection(
      accessToken: "token", collection: collection.copy { $0.summary = "Big ships" },
      seriesIds: ["7", "9", "7", "x"])
    expectRequest(
      http.requests.single(), "POST", "http://kavita.example/api/Collection/update-series",
      body:
        #"{"tag":{"id":5,"title":"Space operas","summary":"Big ships","coverImageLocked":true,"promoted":true},"seriesIdsToRemove":[7,9]}"#
    )
  }
  @Test("nothing is sent without a series to take out") func empty() async throws {
    let http = HTTPFixture()
    try await http.lists.removeSeriesFromCollection(
      accessToken: "token", collection: collection, seriesIds: ["not-a-number"])
    #expect(http.requests.isEmpty)
  }
  @Test("deleting names the collection as its tag") func delete() async throws {
    let http = HTTPFixture()
    try await http.lists.deleteCollection(accessToken: "token", collectionId: "5")
    expectRequest(http.requests.single(), "DELETE", "http://kavita.example/api/Collection?tagId=5")
  }
  @Test("an expired token says so, so the caller can refresh it") func expired() async throws {
    let http = HTTPFixture { _ in StubReply(status: 401) }
    await #expect(throws: KavitaUnauthorizedException()) {
      try await http.lists.deleteCollection(accessToken: "token", collectionId: "5")
    }
  }
}
