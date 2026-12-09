import Foundation
import Testing
import CoreNetwork

private final class BenchmarkBodyProtocol: URLProtocol, @unchecked Sendable {
  static let bodySize = 256 * 1024 * 1024

  override class func canInit(with request: URLRequest) -> Bool {
    request.url?.host == "core-network-benchmark.invalid"
  }

  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

  override func startLoading() {
    guard let url = request.url else { return }
    let response = URLResponse(url: url, mimeType: "application/octet-stream",
      expectedContentLength: Self.bodySize, textEncodingName: nil)
    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
    let chunk = Data(repeating: 42, count: 64 * 1024)
    for _ in 0..<(Self.bodySize / chunk.count) {
      client?.urlProtocol(self, didLoad: chunk)
    }
    client?.urlProtocolDidFinishLoading(self)
  }

  override func stopLoading() {}
}

struct StreamingDownloadBenchmarkTest {
  // Opt in by temporarily removing .disabled, then run:
  // scripts/kit-test.sh -c release -debug-info-format none --filter StreamingDownloadBenchmarkTest
  @Test(.disabled("Opt-in 256 MiB performance benchmark; remove this trait and run with release optimization."))
  func urlSessionAsyncBytes256MiB() async throws {
    let destination = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: destination) }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [BenchmarkBodyProtocol.self]
    let session = URLSession(configuration: configuration)
    defer { session.invalidateAndCancel() }
    let url = try #require(URL(string: "https://core-network-benchmark.invalid/body"))
    let (bytes, _) = try await session.bytes(from: url)
    let start = ContinuousClock.now
    try await writeBody(bytes, to: destination)
    let elapsed = start.duration(to: .now)
    let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
    print("CoreNetwork benchmark: URLSession.AsyncBytes 256 MiB seconds=\(seconds) MiB/s=\(256 / seconds)")
    let attributes = try FileManager.default.attributesOfItem(atPath: destination.path)
    #expect((attributes[.size] as? NSNumber)?.intValue == BenchmarkBodyProtocol.bodySize)
    let contents = try Data(contentsOf: destination, options: .mappedIfSafe)
    #expect(contents.allSatisfy { $0 == 42 })
  }
}
