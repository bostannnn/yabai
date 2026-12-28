import Foundation
import Synchronization
import Testing

@testable import DataKavita

struct StubReply: Sendable {
  var body: Data
  var status: Int
  var headers: [String: String]
  init(_ text: String = "", status: Int = 200, headers: [String: String] = [:]) {
    body = Data(text.utf8)
    self.status = status
    self.headers = headers
  }
}
final class HTTPFixture: Sendable {
  let session: URLSession
  let id: String
  let state: StubState
  init(_ handler: @escaping @Sendable (URLRequest) throws -> StubReply = { _ in StubReply() }) {
    let id = UUID().uuidString
    let state = StubState(handler: handler)
    self.id = id
    self.state = state
    KavitaURLProtocol.registry.withLock { $0[id] = state }
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [KavitaURLProtocol.self]
    config.httpAdditionalHeaders = ["X-Kavita-Test": id]
    session = URLSession(configuration: config)
  }
  deinit {
    session.invalidateAndCancel()
    _ = KavitaURLProtocol.registry.withLock { $0.removeValue(forKey: id) }
  }
  var requests: [URLRequest] { state.requests.withLock { $0 } }
  var api: KtorKavitaApi { KtorKavitaApi(httpClient: session, baseUrl: "http://kavita.example/") }
  var lists: KtorKavitaListsApi {
    KtorKavitaListsApi(httpClient: session, baseUrl: "http://kavita.example/")
  }
}
final class StubState: Sendable {
  let handler: @Sendable (URLRequest) throws -> StubReply
  let requests = Mutex<[URLRequest]>([])
  init(handler: @escaping @Sendable (URLRequest) throws -> StubReply) { self.handler = handler }
}
final class KavitaURLProtocol: URLProtocol, @unchecked Sendable {
  static let registry = Mutex<[String: StubState]>([:])
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    do {
      let id = request.value(forHTTPHeaderField: "X-Kavita-Test") ?? ""
      guard let state = Self.registry.withLock({ $0[id] }) else {
        throw KavitaError("Unknown test session")
      }
      var captured = request
      if captured.httpBody == nil, let stream = captured.httpBodyStream {
        stream.open()
        defer { stream.close() }
        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
          let count = stream.read(&buffer, maxLength: buffer.count)
          if count < 0 { throw stream.streamError ?? KavitaError("Request stream failed") }
          if count == 0 { break }
          body.append(contentsOf: buffer.prefix(count))
        }
        captured.httpBody = body
      }
      state.requests.withLock { $0.append(captured) }
      let reply = try state.handler(captured)
      let response = HTTPURLResponse(
        url: request.url!, statusCode: reply.status, httpVersion: "HTTP/1.1",
        headerFields: ["Content-Type": "application/json"].merging(reply.headers) { $1 })!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: reply.body)
      client?.urlProtocolDidFinishLoading(self)
    } catch { client?.urlProtocol(self, didFailWithError: error) }
  }
  override func stopLoading() {}
}
extension URLRequest {
  var bodyText: String { String(decoding: httpBody ?? Data(), as: UTF8.self) }
  func query(_ name: String) -> String? {
    URLComponents(url: url!, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?
      .value
  }
}
func expectRequest(
  _ request: URLRequest, _ method: String, _ url: String, body: String? = nil,
  token: String? = "token", sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(request.httpMethod == method, sourceLocation: sourceLocation)
  #expect(request.url?.absoluteString == url, sourceLocation: sourceLocation)
  #expect(
    request.value(forHTTPHeaderField: "Authorization") == token.map { "Bearer " + $0 },
    sourceLocation: sourceLocation)
  if let body {
    #expect(request.bodyText == body, sourceLocation: sourceLocation)
    #expect(
      request.value(forHTTPHeaderField: "Content-Type") == "application/json",
      sourceLocation: sourceLocation)
  }
}
