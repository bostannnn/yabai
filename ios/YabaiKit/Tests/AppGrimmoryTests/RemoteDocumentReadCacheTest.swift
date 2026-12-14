import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import AppGrimmory

struct RemoteDocumentReadCacheTest {
  private let root = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  private let api = RecordingGrimmoryReadApi()
  private let policy = RemoteSourceConnectivityPolicy()
  private let item = ReadableItem(
    id: "grimmory:book:1", sourceType: .GRIMMORY,
    libraryId: SourceType.GRIMMORY.remoteLibraryId("library-1"), remoteId: "book-1",
    remoteFileType: "epub", title: "Book", format: .EPUB)

  private func cache(signedIn: Bool = true) -> RemoteDocumentReadCache {
    let session = GrimmoryStoredSession(
      displayName: "Grimmory", baseUrl: "https://grimmory.example",
      username: "reader", accessToken: "access", refreshToken: "refresh")
    return RemoteDocumentReadCache(
      cacheDirectory: root.appendingPathComponent("cache"),
      grimmoryApiFactory: ClosureGrimmoryApiFactory { [api] _ in api },
      grimmoryCredentialStore: FakeGrimmoryCredentialStore(signedIn ? session : nil),
      remoteSourceConnectivityPolicy: policy)
  }

  @Test("online grimmory epub read writes reader cache without persistent download")
  func onlineGrimmoryEpubReadWritesReaderCacheWithoutPersistentDownload() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    policy.markReachable(.GRIMMORY)
    let uri = try await cache().documentUriForReading(item)
    let file = try #require(uri)
    #expect(file.isFileURL)
    #expect(try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true)
    #expect(file.path.contains("/cache/"))
    #expect(try String(contentsOf: file, encoding: .utf8) == "reader-cache")
    #expect(api.downloadedBookIds == ["book-1"])
  }

  @Test("successful grimmory reader cache fetch marks source reachable")
  func successfulGrimmoryReaderCacheFetchMarksSourceReachable() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    #expect(try await cache().documentUriForReading(item) != nil)
    #expect(api.downloadedBookIds == ["book-1"])
    #expect(policy.reachabilityFor(.GRIMMORY) == .Online)
  }

  @Test("missing grimmory reader cache does not fetch while source is offline")
  func missingGrimmoryReaderCacheDoesNotFetchWhileSourceIsOffline() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    policy.markUnavailable(.GRIMMORY)
    #expect(try await cache().documentUriForReading(item) == nil)
    #expect(api.downloadedBookIds.isEmpty)
    #expect(policy.reachabilityFor(.GRIMMORY) == .Offline)
  }

  @Test("cached grimmory reader cache reuse does not mark source reachable")
  func cachedGrimmoryReaderCacheReuseDoesNotMarkSourceReachable() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    policy.markReachable(.GRIMMORY)
    let subject = cache()
    #expect(try await subject.documentUriForReading(item) != nil)
    policy.markUnavailable(.GRIMMORY)
    #expect(try await subject.documentUriForReading(item) != nil)
    #expect(api.downloadedBookIds == ["book-1"])
    #expect(policy.reachabilityFor(.GRIMMORY) == .Offline)
  }

  @Test("cached grimmory reader cache opens while source probe is checking")
  func cachedGrimmoryReaderCacheOpensWhileSourceProbeIsChecking() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    policy.markReachable(.GRIMMORY)
    #expect(try await cache().documentUriForReading(item) != nil)
    policy.markChecking(.GRIMMORY)
    let checking = cache(signedIn: false)
    #expect(try await checking.documentUriForReading(item) != nil)
    #expect(checking.hasCachedDocument(item))
    #expect(api.downloadedBookIds == ["book-1"])
    #expect(policy.reachabilityFor(.GRIMMORY) == .Checking)
  }

  @Test func fullDiskDoesNotMakeAnOnlineServerUnavailable() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    policy.markReachable(.GRIMMORY)
    api.failWrite.withLock { $0 = true }
    let subject = cache()
    await #expect(throws: CocoaError.self) { try await subject.documentUriForReading(item) }
    #expect(!subject.hasCachedDocument(item))
    #expect(policy.reachabilityFor(.GRIMMORY) == .Online)
    api.failWrite.withLock { $0 = false }
    #expect(try await subject.documentUriForReading(item) != nil)
    #expect(api.downloadedBookIds == ["book-1", "book-1"])
  }

  @Test func addedDocumentCacheDelegatesBothMethodsAndSharesOneDownload() async throws {
    defer { try? FileManager.default.removeItem(at: root) }
    let subject: any SourceDocumentReadCache = GrimmoryDocumentReadCache(cache: cache())
    #expect(!subject.hasCachedDocument(item))
    async let first = subject.documentUriForReading(item)
    async let second = subject.documentUriForReading(item)
    let urls = try await (first, second)
    #expect(urls.0 != nil)
    #expect(urls.0 == urls.1)
    #expect(subject.hasCachedDocument(item))
    #expect(api.downloadedBookIds == ["book-1"])
  }
}

private final class RecordingGrimmoryReadApi: StubGrimmoryApi {
  private let ids = Mutex<[String]>([])
  let failWrite = Mutex(false)
  var downloadedBookIds: [String] { ids.withLock { $0 } }
  func downloadBookContent(accessToken: String, bookId: String, destination: URL, bookType: String?)
    async throws
  {
    ids.withLock { $0.append(bookId) }
    try Data("reader-cache".utf8).write(to: destination)
    if failWrite.withLock({ $0 }) { throw CocoaError(.fileWriteOutOfSpace) }
  }
}
