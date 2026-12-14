import CoreNetwork
import Foundation
import Synchronization
import Testing

@testable import DataGrimmory

struct GrimmoryTransportRegressionTests {
  @Test func partialContentIsRejectedBeforeOpeningTheFile() async throws {
    let http = HTTPFixture { _ in StubReply("short", status: 206) }
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)
    await #expect(throws: URLError.self) {
      try await http.api.downloadBookContent(
        accessToken: "token", bookId: "42", destination: destination)
    }
    #expect(try Data(contentsOf: destination) == Data("keep".utf8))
  }

  @Test func unauthorizedRejectsHeadersBeforeFailingBody() async throws {
    let http = StreamingHTTPFixture(mode: .failingUnauthorized)
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)
    await #expect(throws: GrimmoryUnauthorizedException.self) {
      try await http.api.downloadBookContent(
        accessToken: "expired", bookId: "42", destination: destination)
    }
    #expect(try Data(contentsOf: destination) == Data("keep".utf8))
    try await waitFor { http.state.snapshot.stopped }
    #expect(!http.state.snapshot.finished)
  }
  @Test(arguments: ["cover", "libraries", "shelves", "magic"])
  func bufferedUnauthorizedResponseStillRejectsToken(call: String) async throws {
    let http = HTTPFixture { _ in StubReply(#"{"message":"expired"}"#, status: 401) }
    await #expect(throws: GrimmoryUnauthorizedException.self) {
      switch call {
      case "cover": _ = try await http.api.downloadBookCover(accessToken: "expired", bookId: "42")
      case "libraries": _ = try await http.api.getLibraries(accessToken: "expired")
      case "shelves": _ = try await http.api.shelves.getShelves(accessToken: "expired")
      default: _ = try await http.api.magicShelves.getMagicShelves(accessToken: "expired")
      }
    }
  }
  @Test func largeCatalogBodyDecodesEveryEntry() async throws {
    let count = 2_000
    let description = String(repeating: "A book description. ", count: 80)
    let books = (1...count).map { id in
      #"{"id":\#(id),"libraryId":4,"primaryFile":{"bookType":"EPUB"},"metadata":{"description":"\#(description)"}}"#
    }
    let body = "[" + books.joined(separator: ",") + "]"
    #expect(body.utf8.count > 1_048_576)
    let http = HTTPFixture { _ in StubReply(body) }
    let entries = try await http.api.getAllBookEntries(accessToken: "token")
    #expect(entries.count == count)
  }
  @Test func callerCancellationStopsBufferedRequest() async throws {
    let http = StreamingHTTPFixture(mode: .trickle(status: 200))
    let task = Task { try await http.api.getLibraries(accessToken: "token") }
    defer { task.cancel() }
    try await waitFor { http.state.snapshot.chunks >= 2 }
    task.cancel()
    do {
      _ = try await task.value
      Issue.record("Expected cancellation")
    } catch {
      #expect(error is CancellationError || (error as? URLError)?.code == .cancelled)
      #expect(!isRetryableNetworkFailure(error))
    }
    try await waitFor { http.state.snapshot.stopped }
    #expect(!http.state.snapshot.finished)
  }
  @Test func otherDownloadErrorsStillReadBodyForMessage() async throws {
    let http = StreamingHTTPFixture(mode: .problemDetails)
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)
    do {
      try await http.api.downloadBookContent(
        accessToken: "token", bookId: "42", destination: destination)
      Issue.record("Expected refusal")
    } catch let error as GrimmoryError { #expect(error.message == "busy") }
    #expect(http.state.snapshot.finished)
    #expect(try Data(contentsOf: destination) == Data("keep".utf8))
  }
  @Test func callerCancellationStopsStream() async throws {
    let http = StreamingHTTPFixture(mode: .trickle(status: 200))
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    let task = Task {
      try await http.api.downloadBookContent(
        accessToken: "token", bookId: "42", destination: destination)
    }
    defer { task.cancel() }
    try await waitFor { http.state.snapshot.chunks >= 2 }
    task.cancel()
    do {
      try await task.value
      Issue.record("Expected cancellation")
    } catch {
      #expect(error is CancellationError || (error as? URLError)?.code == .cancelled)
      #expect(!isRetryableNetworkFailure(error))
    }
    try await waitFor { http.state.snapshot.stopped }
    #expect(!http.state.snapshot.finished)
  }
}

private func temporaryDestination() -> URL {
  FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
}

private func waitFor(_ predicate: @Sendable () -> Bool) async throws {
  let limit = ContinuousClock.now.advanced(by: .seconds(2))
  while !predicate() {
    guard ContinuousClock.now < limit else {
      throw GrimmoryError("Timed out waiting for test transport")
    }
    try await Task.sleep(for: .milliseconds(10))
  }
}

private enum StreamingMode: Sendable {
  case failingUnauthorized
  case trickle(status: Int)
  case problemDetails
  var status: Int {
    switch self {
    case .failingUnauthorized: 401
    case .trickle(let status): status
    case .problemDetails: 503
    }
  }
}

private final class StreamingState: Sendable {
  struct Snapshot {
    var request: URLRequest?
    var chunks = 0
    var stopped = false
    var finished = false
  }
  let mode: StreamingMode
  let values = Mutex(Snapshot())
  var snapshot: Snapshot { values.withLock { $0 } }
  init(mode: StreamingMode) { self.mode = mode }
}

private final class StreamingHTTPFixture: Sendable {
  let id: String
  let session: URLSession
  let state: StreamingState
  init(mode: StreamingMode) {
    let id = UUID().uuidString
    let state = StreamingState(mode: mode)
    self.id = id
    self.state = state
    StreamingURLProtocol.registry.withLock { $0[id] = state }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StreamingURLProtocol.self]
    configuration.httpAdditionalHeaders = ["X-Grimmory-Stream-Test": id]
    session = URLSession(configuration: configuration)
  }
  var api: KtorGrimmoryApi {
    KtorGrimmoryApi(httpClient: session, baseUrl: "http://grimmory.example")
  }
  deinit {
    session.invalidateAndCancel()
    _ = StreamingURLProtocol.registry.withLock { $0.removeValue(forKey: id) }
  }
}

private final class StreamingURLProtocol: URLProtocol, @unchecked Sendable {
  static let registry = Mutex<[String: StreamingState]>([:])
  private let queue = DispatchQueue(label: "GrimmoryTransportRegressionTests.stream")
  // Accessed only on queue, including callbacks and cancellation.
  private var stopped = false
  private var state: StreamingState?
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    queue.async { [self] in
      guard !stopped else { return }
      let id = request.value(forHTTPHeaderField: "X-Grimmory-Stream-Test") ?? ""
      guard let state = Self.registry.withLock({ $0[id] }) else {
        client?.urlProtocol(self, didFailWithError: URLError(.badURL))
        return
      }
      self.state = state
      state.values.withLock { $0.request = request }
      let response = HTTPURLResponse(
        url: request.url!, statusCode: state.mode.status, httpVersion: "HTTP/1.1",
        headerFields: ["Content-Type": "application/json"])!
      client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      switch state.mode {
      case .failingUnauthorized:
        emit("{\"message\":")
        schedule(after: 0.3) {
          state.values.withLock { $0.finished = true }
          self.client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
        }
      case .trickle:
        emit("{")
        // Valid JSON if allowed to complete; bytes keep arriving well inside every idle interval.
        for step in 1...100 {
          schedule(after: Double(step) * 0.02) { self.emit(" ") }
        }
        schedule(after: 2.1) {
          self.emit("}")
          state.values.withLock { $0.finished = true }
          self.client?.urlProtocolDidFinishLoading(self)
        }
      case .problemDetails:
        emit("{\"message\":")
        schedule(after: 0.05) {
          self.emit("\"busy\"}")
          state.values.withLock { $0.finished = true }
          self.client?.urlProtocolDidFinishLoading(self)
        }
      }
    }
  }

  private func emit(_ text: String) {
    state?.values.withLock { $0.chunks += 1 }
    client?.urlProtocol(self, didLoad: Data(text.utf8))
  }

  private func schedule(after seconds: Double, _ action: @escaping @Sendable () -> Void) {
    queue.asyncAfter(deadline: .now() + seconds) { [self] in
      if !stopped { action() }
    }
  }

  override func stopLoading() {
    queue.async { [self] in
      stopped = true
      state?.values.withLock { $0.stopped = true }
    }
  }
}
