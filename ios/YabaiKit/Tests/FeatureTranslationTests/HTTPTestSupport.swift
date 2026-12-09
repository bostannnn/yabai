import Foundation
import Synchronization
import Testing

@testable import FeatureTranslation

struct StubReply: Sendable {
  var body: Data
  var status: Int
  var hang = false
  var bodyError: URLError? = nil
  init(_ text: String = "", status: Int = 200) {
    body = Data(text.utf8)
    self.status = status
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
    TranslationURLProtocol.registry.withLock { $0[id] = state }
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [TranslationURLProtocol.self]
    config.httpAdditionalHeaders = ["X-Translation-Test": id]
    session = URLSession(configuration: config)
  }
  deinit {
    session.invalidateAndCancel()
    _ = TranslationURLProtocol.registry.withLock { $0.removeValue(forKey: id) }
  }
  var requests: [URLRequest] { state.requests.withLock { $0 } }

}
final class StubState: Sendable {
  let handler: @Sendable (URLRequest) throws -> StubReply
  let requests = Mutex<[URLRequest]>([])
  init(handler: @escaping @Sendable (URLRequest) throws -> StubReply) { self.handler = handler }
}
final class TranslationURLProtocol: URLProtocol, @unchecked Sendable {
  static let registry = Mutex<[String: StubState]>([:])
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    do {
      let id = request.value(forHTTPHeaderField: "X-Translation-Test") ?? ""
      guard let state = Self.registry.withLock({ $0[id] }) else {
        throw TestError("Unknown test session")
      }
      var captured = request
      if captured.httpBody == nil, let stream = captured.httpBodyStream {
        stream.open()
        defer { stream.close() }
        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
          let count = stream.read(&buffer, maxLength: buffer.count)
          if count < 0 { throw stream.streamError ?? TestError("Request stream failed") }
          if count == 0 { break }
          body.append(contentsOf: buffer.prefix(count))
        }
        captured.httpBody = body
      }
      state.requests.withLock { $0.append(captured) }
      let reply = try state.handler(captured)
      if reply.hang { return }
      let response = HTTPURLResponse(
        url: request.url!, statusCode: reply.status, httpVersion: "HTTP/1.1",
        headerFields: ["Content-Type": "application/json"])!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client?.urlProtocol(self, didLoad: reply.body)
      if let error = reply.bodyError {
        client?.urlProtocol(self, didFailWithError: error)
        return
      }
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

struct TestError: Error {
  let message: String
  init(_ message: String = "test failure") { self.message = message }
}
