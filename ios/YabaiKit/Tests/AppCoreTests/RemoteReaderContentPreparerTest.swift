import AppCore
import CoreModel
import DataRepository
import FeatureDownloads
import Foundation
import Testing

final class ReaderPreparationDownloads: RemoteItemDownloadDataSource {
  let sourceType = SourceType.KAVITA
  let calls = CurrentValueFlow(0)
  let stored: URL?
  let result: RemoteItemDownloadResult?
  let error: (any Error)?
  init(stored: URL? = nil, result: RemoteItemDownloadResult? = nil, error: (any Error)? = nil) {
    self.stored = stored
    self.result = result
    self.error = error
  }
  func storedDocumentUri(item: ReadableItem) -> URL? { stored }
  func prepareDocumentForReading(item: ReadableItem) async throws -> RemoteItemDownloadResult? {
    calls.update { $0 += 1 }
    if let error { throw error }
    return result
  }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { stored ?? result?.uri }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet { [] }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}

struct RemoteReaderContentPreparerTest {
  let policy = RemoteSourceConnectivityPolicy()
  let item = readerRemoteItem(.KAVITA, .PDF, title: "Remote PDF")
  let network = RemoteItemDownloadResult(
    uri: URL(fileURLWithPath: "/tmp/downloaded.pdf"), downloadedFromNetwork: true)

  private func prepare(_ data: ReaderPreparationDownloads) async throws
    -> RemoteReaderContentPreparationResult
  {
    try await RemoteReaderContentPreparer(
      remoteDownloadDataSources: [data],
      remoteSourceConnectivityPolicy: policy
    ).prepare(item: item)
  }

  @Test("stored document preparation does not mark source reachable while offline")
  func stored() async throws {
    policy.markUnavailable(.KAVITA)
    let data = ReaderPreparationDownloads(stored: URL(fileURLWithPath: "/tmp/cached.pdf"))
    #expect(try await prepare(data) == .Ready)
    #expect(data.calls.value == 0)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }

  @Test("network preparation result marks source reachable")
  func networkPreparation() async throws {
    #expect(try await prepare(.init(result: network)) == .Ready)
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test("missing document preparation is blocked while source is offline")
  func missing() async throws {
    policy.markUnavailable(.KAVITA)
    let data = ReaderPreparationDownloads(result: network)
    guard case .Failure(let failure) = try await prepare(data) else {
      Issue.record("Expected failure")
      return
    }
    #expect(failure.throwable is RemoteSourceUnavailableException)
    #expect(data.calls.value == 0)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }
}
