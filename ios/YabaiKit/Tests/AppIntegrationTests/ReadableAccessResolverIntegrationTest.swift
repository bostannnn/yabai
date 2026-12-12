import AppCore
import AppGrimmory
import CoreModel
import DataRepository
import Foundation
import Testing

struct ReadableAccessResolverIntegrationTest {
  @Test("offline cached readable file opens locally where supported")
  func offlineCachedBook() throws {
    let item = ReadableItem(
      id: SourceType.GRIMMORY.remoteItemId("item-1"), sourceType: .GRIMMORY,
      libraryId: SourceType.GRIMMORY.remoteLibraryId("library-1"), remoteId: "item-1",
      title: "Remote Item", format: .EPUB)
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.GRIMMORY)
    let files = FileManager.default
    let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try files.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
      do { try files.removeItem(at: root) } catch { Issue.record(error) }
    }
    let directory = root.appendingPathComponent("grimmory-reader-documents", isDirectory: true)
    try files.createDirectory(at: directory, withIntermediateDirectories: false)
    let name = item.grimmoryCacheFileName(extension: rootLower(item.format.rawValue))
    try Data("cached document".utf8).write(to: directory.appendingPathComponent(name))
    let cache = AppGrimmory.RemoteDocumentReadCache(
      cacheDirectory: root, grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in
        Issue.record("Unexpected remote read for cached item.")
        return RecordingStartupGrimmoryApi()
      }, grimmoryCredentialStore: FakeGrimmoryCredentialStore(), remoteSourceConnectivityPolicy: policy)
    let resolver = ReadableAccessResolver(
      remoteItemLocalAvailability: .init(
        remoteDownloadDataSources: [], documentReadCaches: [.GRIMMORY: GrimmoryDocumentReadCache(cache: cache)]),
      remoteSourceConnectivityPolicy: policy)

    #expect(resolver.resolve(item: item) == .DownloadedRemoteFile)
  }
}
