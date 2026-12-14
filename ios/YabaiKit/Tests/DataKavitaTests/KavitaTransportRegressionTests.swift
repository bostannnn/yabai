import CoreNetwork
import Foundation
import Synchronization
import Testing

@testable import DataKavita

struct KavitaTransportRegressionTests {
  @Test func partialContentIsRejectedBeforeOpeningTheFile() async throws {
    let http = HTTPFixture { _ in StubReply("short", status: 206) }
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)
    await #expect(throws: URLError.self) {
      try await http.api.downloadChapter(
        accessToken: "token", chapterId: "42", apiKey: nil, destination: destination)
    }
    #expect(try Data(contentsOf: destination) == Data("keep".utf8))
  }

  @Test func unauthorizedDownloadRejectsHeadersBeforeFailingBody() async throws {
    let http = StreamingHTTPFixture(mode: .failingUnauthorized)
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)

    await #expect(throws: KavitaUnauthorizedException("Kavita access token was rejected.")) {
      try await http.api.downloadChapter(
        accessToken: "expired", chapterId: "42", apiKey: nil, destination: destination)
    }

    #expect(try Data(contentsOf: destination) == Data("keep".utf8))
    try await waitFor { http.state.snapshot.stopped }
    #expect(!http.state.snapshot.finished)
  }

  @Test(arguments: ReaderCall.allCases)
  func tricklingBodyExceedsOverallDeadline(call: ReaderCall) async throws {
    let http = StreamingHTTPFixture(mode: .trickle(status: call == .downloadError ? 503 : 200))
    let configuredTimeouts = Mutex<[TimeInterval]>([])
    let api = KtorKavitaApi(
      httpClient: http.session, baseUrl: "http://kavita.example",
      readerDeadline: KavitaRequestDeadline(duration: { seconds in
        configuredTimeouts.withLock { $0.append(seconds) }
        return .seconds(seconds / 100)
      }))
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)

    do {
      try await call.perform(api, destination: destination)
      Issue.record("Expected the overall deadline to stop the trickling body")
    } catch {
      #expect((error as? URLError)?.code == .timedOut)
      #expect(isRetryableNetworkFailure(error))
    }

    try await waitFor { http.state.snapshot.stopped }
    let snapshot = http.state.snapshot
    #expect(snapshot.chunks >= 2)
    #expect(!snapshot.finished)
    #expect(snapshot.request?.timeoutInterval == call.timeout)
    #expect(configuredTimeouts.withLock { $0 } == [call.timeout])
    if call == .downloadError {
      #expect(try Data(contentsOf: destination) == Data("keep".utf8))
    }
  }

  @Test func otherDownloadErrorsStillReadBodyForMessage() async throws {
    let http = StreamingHTTPFixture(mode: .problemDetails)
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    try Data("keep".utf8).write(to: destination)

    await #expect(throws: KavitaError("Kavita request failed (503 Service Unavailable): busy")) {
      try await http.api.downloadChapter(
        accessToken: "token", chapterId: "42", apiKey: nil, destination: destination)
    }
    #expect(http.state.snapshot.finished)
    #expect(try Data(contentsOf: destination) == Data("keep".utf8))
  }

  @Test(arguments: ReaderCall.allCases)
  func callerCancellationStopsBodyWithoutBecomingTimeout(call: ReaderCall) async throws {
    let http = StreamingHTTPFixture(mode: .trickle(status: call == .downloadError ? 503 : 200))
    let destination = temporaryDestination()
    defer { try? FileManager.default.removeItem(at: destination) }
    let task = Task { try await call.perform(http.api, destination: destination) }
    defer { task.cancel() }
    try await waitFor { http.state.snapshot.chunks >= 2 }
    task.cancel()
    do {
      try await task.value
      Issue.record("Expected caller cancellation")
    } catch {
      #expect(error is CancellationError)
      #expect(!isRetryableNetworkFailure(error))
    }
    try await waitFor { http.state.snapshot.stopped }
    #expect(!http.state.snapshot.finished)
  }
}

enum ReaderCall: CaseIterable, Sendable {
  case info, image, thumbnail, download, downloadError

  var timeout: TimeInterval {
    switch self {
    case .info: 30
    case .image, .thumbnail: 45
    case .download, .downloadError: 120
    }
  }

  func perform(_ api: KtorKavitaApi, destination: URL) async throws {
    switch self {
    case .info:
      _ = try await api.getChapterInfo(accessToken: "token", chapterId: "42")
    case .image:
      _ = try await api.downloadPageImage(
        accessToken: "token", chapterId: "42", pageIndex: 0, apiKey: nil)
    case .thumbnail:
      _ = try await api.downloadPageThumbnail(
        accessToken: "token", chapterId: "42", pageNumber: 1, apiKey: nil)
    case .download, .downloadError:
      try await api.downloadChapter(
        accessToken: "token", chapterId: "42", apiKey: nil, destination: destination)
    }
  }
}

private func temporaryDestination() -> URL {
  FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
}

private func waitFor(_ predicate: @Sendable () -> Bool) async throws {
  let limit = ContinuousClock.now.advanced(by: .seconds(2))
  while !predicate() {
    guard ContinuousClock.now < limit else { throw KavitaError("Timed out waiting for test transport") }
    try await Task.sleep(for: .milliseconds(10))
  }
}

private enum StreamingMode: Sendable {
  case failingUnauthorized, trickle(status: Int), problemDetails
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
    configuration.httpAdditionalHeaders = ["X-Kavita-Stream-Test": id]
    session = URLSession(configuration: configuration)
  }
  var api: KtorKavitaApi { KtorKavitaApi(httpClient: session, baseUrl: "http://kavita.example") }
  deinit {
    session.invalidateAndCancel()
    _ = StreamingURLProtocol.registry.withLock { $0.removeValue(forKey: id) }
  }
}

private final class StreamingURLProtocol: URLProtocol, @unchecked Sendable {
  static let registry = Mutex<[String: StreamingState]>([:])
  private let queue = DispatchQueue(label: "KavitaTransportRegressionTests.stream")
  // Accessed only on queue, including callbacks and cancellation.
  private var stopped = false
  private var state: StreamingState?
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    queue.async { [self] in
      guard !stopped else { return }
      let id = request.value(forHTTPHeaderField: "X-Kavita-Stream-Test") ?? ""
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
