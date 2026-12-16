import CoreNetwork
import Foundation
import Testing

private actor TransferLog {
  var samples: [(count: Int64, total: Int64?)] = []
  func append(_ count: Int64, _ total: Int64?) { samples.append((count, total)) }
}

/// Uses the shared slow HTTP fixture in docs/design/loop-system/implementation/native/loop-fixes.
struct LoopbackTransferTest {
  private static var port: UInt16? {
    ProcessInfo.processInfo.environment["YABAI_LOOPBACK_TEST_PORT"].flatMap(UInt16.init)
  }

  @Test(.enabled(if: port != nil))
  func interruptedResponseFailsThenRetryOverwritesThePartialFile() async throws {
    let port = try #require(Self.port)
    let session = URLSession(configuration: .ephemeral)
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {
      session.invalidateAndCancel()
      try? FileManager.default.removeItem(at: file)
    }
    func fetch(_ path: String, _ log: TransferLog) async throws {
      let url = try #require(URL(string: "http://127.0.0.1:\(port)/\(path)"))
      let (bytes, response) = try await session.bytes(from: url)
      let http = try #require(response as? HTTPURLResponse)
      try await BodyProgress.$report.withValue({ count, length in await log.append(count, length) }) {
        try await writeDocumentBody(bytes, response: http, to: file)
      }
    }

    let short = TransferLog()
    do {
      try await fetch("short", short)
      Issue.record("Accepted a truncated document")
    } catch is URLError {}
    #expect(try (1...32768).contains(Data(contentsOf: file).count))
    #expect(await short.samples.first?.total == 65536)
    let known = TransferLog()
    try await fetch("known", known)
    let samples = await known.samples
    #expect(samples.first?.count ?? 65536 < 65536)
    #expect(samples.last?.count == 65536 && samples.last?.total == 65536)
    let payload = Data((0..<65536).map { UInt8($0 / 8192) })
    #expect(try Data(contentsOf: file) == payload)
    let unknown = TransferLog()
    try await fetch("unknown", unknown)
    let indefinite = await unknown.samples
    #expect(!indefinite.isEmpty && indefinite.allSatisfy { $0.total == nil })
    #expect(try Data(contentsOf: file) == payload)
  }

  @Test(.enabled(if: port != nil))
  func cancellationStopsTheActiveStreamAndRetryReplacesThePartialFile() async throws {
    let port = try #require(Self.port)
    let session = URLSession(configuration: .ephemeral)
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {
      session.invalidateAndCancel()
      try? FileManager.default.removeItem(at: file)
    }
    let url = try #require(URL(string: "http://127.0.0.1:\(port)/known"))
    @Sendable func fetch() async throws {
      let (bytes, response) = try await session.bytes(from: url)
      let http = try #require(response as? HTTPURLResponse)
      try await writeDocumentBody(bytes, response: http, to: file)
    }
    let transfer = Task {
      try await BodyProgress.$report.withValue({ _, _ in
        withUnsafeCurrentTask { $0?.cancel() }
      }) { try await fetch() }
    }
    do {
      try await transfer.value
      Issue.record("Cancelled transfer finished as a successful download")
    } catch is CancellationError {
    } catch let error as URLError where error.code == .cancelled {}
    #expect(transfer.isCancelled)
    #expect(try (1..<65536).contains(Data(contentsOf: file).count))
    try await fetch()
    #expect(try Data(contentsOf: file) == Data((0..<65536).map { UInt8($0 / 8192) }))
  }
}
