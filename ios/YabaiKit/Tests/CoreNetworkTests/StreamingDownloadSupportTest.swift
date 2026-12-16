import Foundation
import Testing
import CoreNetwork

private actor ByteSample {
  var received: Int64 = 0
  var total: Int64?
  func record(_ count: Int64, length: Int64?) {
    received = count
    total = length
  }
}

private enum BodyFailure: Error, Equatable { case interrupted }

private struct MemoryBytes: AsyncSequence, Sendable {
  typealias Element = UInt8
  let bytes: [UInt8]
  var failure: BodyFailure?

  struct AsyncIterator: AsyncIteratorProtocol {
    var iterator: IndexingIterator<[UInt8]>
    let failure: BodyFailure?
    mutating func next() async throws -> UInt8? {
      if let byte = iterator.next() { return byte }
      if let failure { throw failure }
      return nil
    }
  }
  func makeAsyncIterator() -> AsyncIterator { AsyncIterator(iterator: bytes.makeIterator(), failure: failure) }
}

struct StreamingDownloadSupportTest {
  private func withDestination(_ body: (URL) async throws -> Void) async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }
    try await body(directory.appendingPathComponent("download.bin"))
  }

  @Test func allBytesWritten() async throws {
    try await withDestination { (url: URL) async throws in
      let bytes = Array(UInt8.min...UInt8.max)
      try await writeBody(MemoryBytes(bytes: bytes), to: url)
      #expect(try Data(contentsOf: url) == Data(bytes))
    }
  }

  @Test(arguments: [8_192, 8_193, 24_593])
  func chunkBoundariesAndMultipleChunks(count: Int) async throws {
    try await withDestination { (url: URL) async throws in
      let bytes = (0..<count).map { UInt8($0 % 251) }
      try await writeBody(MemoryBytes(bytes: bytes), to: url)
      #expect(try Data(contentsOf: url) == Data(bytes))
    }
  }

  @Test func existingLongerFileTruncated() async throws {
    try await withDestination { (url: URL) async throws in
      try Data(repeating: 255, count: 20_000).write(to: url)
      try await writeBody(MemoryBytes(bytes: [1, 2, 3]), to: url)
      #expect(try Data(contentsOf: url) == Data([1, 2, 3]))
    }
  }

  @Test func emptyBodyCreatesAndTruncatesEmptyFile() async throws {
    try await withDestination { (url: URL) async throws in
      try await writeBody(MemoryBytes(bytes: []), to: url)
      #expect(try Data(contentsOf: url).isEmpty)
      try Data([1, 2, 3]).write(to: url)
      try await writeBody(MemoryBytes(bytes: []), to: url)
      #expect(try Data(contentsOf: url).isEmpty)
    }
  }

  @Test func errorMidStreamPropagates() async throws {
    try await withDestination { (url: URL) async throws in
      await #expect(throws: BodyFailure.interrupted) {
        try await writeBody(MemoryBytes(bytes: Array(repeating: 42, count: 9_000), failure: .interrupted), to: url)
      }
      #expect(try Data(contentsOf: url) == Data(repeating: 42, count: 8_192))
    }
  }

  @Test func sequenceCancellationPropagates() async throws {
    try await withDestination { (url: URL) async throws in
      let stream = AsyncThrowingStream<UInt8, any Error> { continuation in
        continuation.yield(7)
        continuation.finish(throwing: CancellationError())
      }
      await #expect(throws: CancellationError.self) { try await writeBody(stream, to: url) }
    }
  }

  @Test func callerCancellationIsCheckedEvenForNonCooperatingSequence() async throws {
    try await withDestination { (url: URL) async throws in
      let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        try await writeBody(MemoryBytes(bytes: [1, 2, 3]), to: url)
      }
      await #expect(throws: CancellationError.self) { try await task.value }
      #expect(try Data(contentsOf: url).isEmpty)
    }
  }

  @Test func fileOpenFailurePropagates() async throws {
    try await withDestination { (url: URL) async throws in
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
      await #expect(throws: (any Error).self) { try await writeBody(MemoryBytes(bytes: [1]), to: url) }
    }
  }

  @Test func nonFileDestinationIsRejected() async throws {
    let url = try #require(URL(string: "https://books.example/file"))
    await #expect(throws: CocoaError.self) { try await writeBody(MemoryBytes(bytes: []), to: url) }
  }

  @Test(arguments: [0, 1, 8_192, 8_193, 24_593])
  func urlSessionBytesPreserveChunksAndTruncate(count: Int) async throws {
    try await withDestination { (destination: URL) async throws in
      try Data(repeating: 255, count: 30_000).write(to: destination)
      let configuration = URLSessionConfiguration.ephemeral
      configuration.protocolClasses = [SmallBodyProtocol.self]
      let session = URLSession(configuration: configuration)
      defer { session.invalidateAndCancel() }
      let url = try #require(URL(string: "https://core-network-stream.invalid/\(count)"))
      let (bytes, _) = try await session.bytes(from: url)
      try await writeBody(bytes, to: destination)
      #expect(try Data(contentsOf: destination) == Data((0..<count).map { UInt8($0 % 251) }))
    }
  }

  @Test(arguments: [
    ["Content-Length": "2"], ["Content-Length": "4"], ["Content-Range": "bytes 0-2/4"],
    ["Content-Type": "text/html; charset=UTF-8"],
  ])
  func incompleteOrInvalidDocumentFails(headers: [String: String]) async throws {
    try await withDocumentResponse(count: 3, headers: headers) { bytes, response, destination in
      await #expect(throws: URLError.self) {
        try await writeDocumentBody(bytes, response: response, to: destination)
      }
    }
  }

  @Test func emptyDocumentFailsEvenWithoutALength() async throws {
    try await withDocumentResponse(count: 0, headers: [:]) { bytes, response, destination in
      await #expect(throws: URLError.self) {
        try await writeDocumentBody(bytes, response: response, to: destination)
      }
    }
  }

  @Test(arguments: [
    ["Content-Length": "3"], ["Content-Length": "24", "Content-Encoding": "gzip"],
    ["Transfer-Encoding": "chunked"],
  ])
  func completeOrDecodedDocumentSucceeds(headers: [String: String]) async throws {
    try await withDocumentResponse(count: 3, headers: headers) { bytes, response, destination in
      let sample = ByteSample()
      try await BodyProgress.$report.withValue({ await sample.record($0, length: $1) }) {
        try await writeDocumentBody(bytes, response: response, to: destination)
      }
      #expect(await sample.received == 3)
      #expect(await sample.total == (headers["Content-Length"] == "3" ? 3 : nil))
      #expect(BodyProgress.report == nil)
      #expect(try Data(contentsOf: destination) == Data([0, 1, 2]))
    }
  }

  private func withDocumentResponse(
    count: Int, headers: [String: String],
    check: (URLSession.AsyncBytes, HTTPURLResponse, URL) async throws -> Void
  ) async throws {
    try await withDestination { destination in
      let configuration = URLSessionConfiguration.ephemeral
      configuration.protocolClasses = [SmallBodyProtocol.self]
      let session = URLSession(configuration: configuration)
      defer { session.invalidateAndCancel() }
      let url = try #require(URL(string: "https://core-network-stream.invalid/\(count)"))
      let (bytes, _) = try await session.bytes(from: url)
      defer { bytes.task.cancel() }
      let response = try #require(
        HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers))
      try await check(bytes, response, destination)
    }
  }

  @Test func urlSessionBytesCallerCancellationPropagates() async throws {
    try await withDestination { (destination: URL) async throws in
      try Data([1, 2, 3]).write(to: destination)
      let configuration = URLSessionConfiguration.ephemeral
      configuration.protocolClasses = [SmallBodyProtocol.self]
      let session = URLSession(configuration: configuration)
      defer { session.invalidateAndCancel() }
      let url = try #require(URL(string: "https://core-network-stream.invalid/9000"))
      let (bytes, _) = try await session.bytes(from: url)
      let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        try await writeBody(bytes, to: destination)
      }
      await #expect(throws: CancellationError.self) { try await task.value }
      #expect(try Data(contentsOf: destination).isEmpty)
    }
  }
}

private final class SmallBodyProtocol: URLProtocol, @unchecked Sendable {
  override class func canInit(with request: URLRequest) -> Bool {
    request.url?.host == "core-network-stream.invalid"
  }

  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    guard let url = request.url, let count = Int(url.lastPathComponent), count >= 0 else { return }
    let response = URLResponse(url: url, mimeType: "application/octet-stream",
      expectedContentLength: count, textEncodingName: nil)
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    client?.urlProtocol(self, didLoad: Data((0..<count).map { UInt8($0 % 251) }))
    client?.urlProtocolDidFinishLoading(self)
  }

  override func stopLoading() {}
}
