import AppKavita
import DataKavita
import FeatureLists
import Foundation
import Testing

struct KavitaListsRound1Test {
  @Test func responseFromKavitaMapsReal403ForReadingListsAndCollections() async throws {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [ListRefusalProtocol.self]
    let session = URLSession(configuration: config)
    defer { session.invalidateAndCancel() }
    let store = FakeStore(savedKavitaSession())
    let api = KtorKavitaApi(httpClient: session, baseUrl: savedKavitaSession().baseUrl)
    let factory = ClosureKavitaApiFactory { _ in api }
    let reading = KavitaReadingListClientAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)
    let collection = KavitaCollectionClientAdapter(kavitaApiFactory: factory, kavitaCredentialStore: store)
    let reason = "Kavita request failed (403 Forbidden): Read only"
    await #expect(throws: KavitaError(reason)) {
      try await api.lists.createReadingList(accessToken: "test", title: "Akira")
    }
    await #expect(throws: ListsError.illegalState(reason)) { try await reading.createShelf(name: "Akira") }
    await #expect(throws: ListsError.illegalState(reason)) { try await collection.deleteShelf(remoteId: "9") }
    await #expect(throws: URLError.self) { try await reading.fetchItems(remoteId: "8") }
    await #expect(throws: URLError.self) { try await collection.fetchItems(remoteId: "9") }
  }
}

private final class ListRefusalProtocol: URLProtocol, @unchecked Sendable {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    if request.httpMethod == "GET" {
      client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
      return
    }
    let response = HTTPURLResponse(url: request.url!, statusCode: 403, httpVersion: "HTTP/1.1",
                                   headerFields: ["Content-Type": "application/json"])!
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data(#"{"title":"Forbidden","detail":"Read only"}"#.utf8))
    client?.urlProtocolDidFinishLoading(self)
  }
  override func stopLoading() {}
}
