import CoreModel
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct DownloadAdaptersAddedTest {
  @Test func added_localAvailabilityWithoutReadCache() {
    let source = TestRemoteItemDownloadDataSource(storedItemIds: ["a"])
    let sut = RemoteItemLocalAvailability(remoteDownloadDataSources: [source])
    let a = testReadableItem("a")
    let b = testReadableItem("b")
    let other = testReadableItem("other").copy { $0.sourceType = .GRIMMORY }
    #expect(sut.hasStoredDocument(item: a))
    #expect(!sut.hasStoredDocument(item: b))
    #expect(sut.canStoreDocument(item: a))
    #expect(sut.canStoreDocument(item: b))
    #expect(!sut.canStoreDocument(item: other))
    #expect(sut.withoutStoredDocuments(items: [a, b, other]) == [b, other])
  }
  @Test func added_localAvailabilityWithReadCache() {
    let sut = RemoteItemLocalAvailability(
      remoteDownloadDataSources: [], documentReadCaches: [.KAVITA: TestReadCache()])
    let a = testReadableItem("cached")
    let b = testReadableItem("b")
    #expect(sut.hasStoredDocument(item: a))
    #expect(!sut.canStoreDocument(item: a))
    #expect(!sut.hasStoredDocument(item: b))
    #expect(sut.withoutStoredDocuments(items: [a, b]) == [b])
  }
  @Test func added_sideEffectCallsOnlyFirstMatchingSync() async throws {
    let other = TestProgressSync(.GRIMMORY)
    let first = TestProgressSync(.KAVITA)
    let second = TestProgressSync(.KAVITA)
    let sut = SourceProgressSyncDownloadCompletionSideEffect(sourceProgressSyncs: [
      other, first, second,
    ])
    let item = testReadableItem("a")
    #expect(sut.supports(item: item))
    #expect(!sut.supports(item: item.copy { $0.sourceType = .LOCAL }))
    try await sut.onDownloadCompleted(item: item)
    #expect(other.items.withLock { $0 }.isEmpty)
    #expect(first.items.withLock { $0 } == [item])
    #expect(second.items.withLock { $0 }.isEmpty)
    try await sut.onDownloadCompleted(item: item.copy { $0.sourceType = .LOCAL })
    #expect(first.items.withLock { $0 } == [item])
  }
  @Test func added_defaultPrepareAndResolverUseRequirements() async throws {
    let source = TestRemoteItemDownloadDataSource()
    let erased: any RemoteItemDownloadDataSource = source
    #expect(
      try await erased.prepareDocumentForReading(item: testReadableItem("a"))?.downloadedFromNetwork
        == false)
    #expect(source.downloadedItemIds == ["a"])
    _ = try await erased.getDocumentUri(item: testReadableItem("a"))
    #expect(source.downloadedItemIds == ["a"])
    let list: [any RemoteItemDownloadDataSource] = [UnsupportedSource(), source]
    #expect(
      list.downloadDataSourceFor(item: testReadableItem("a")) is TestRemoteItemDownloadDataSource)
  }
}
private struct TestReadCache: RemoteDocumentReadCache {
  func hasCachedDocument(_ item: ReadableItem) -> Bool { item.id == "cached" }
}
private final class TestProgressSync: SourceProgressSync {
  let sourceType: SourceType
  let items = Mutex<[ReadableItem]>([])
  init(_ source: SourceType) { sourceType = source }
  func syncItem(item: ReadableItem) async throws { items.withLock { $0.append(item) } }
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] { [] }
}
private struct UnsupportedSource: RemoteItemDownloadDataSource {
  let sourceType = SourceType.KAVITA
  func supports(item: ReadableItem) -> Bool { false }
  func storedDocumentUri(item: ReadableItem) -> URL? { nil }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { nil }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet { [] }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}
