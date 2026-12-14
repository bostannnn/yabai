import AppCore
import CoreModel
import DataRepository
import FeatureDownloads
import Testing

struct ReadableAccessResolverTest {
  private func decision(
    _ source: SourceType, _ format: FormatType, _ state: SourceConnectivityState = .Online,
    stored: Bool = false, supported: Bool = true
  ) -> ReadableAccessDecision {
    let item = readerRemoteItem(source, format)
    let policy = RemoteSourceConnectivityPolicy()
    switch state {
    case .Checking: policy.markChecking(source)
    case .Online: policy.markReachable(source)
    default: policy.markUnavailable(source)
    }
    let data = LibraryTestDownloads(stored ? [item.id] : [], source: source)
    return ReadableAccessResolver(
      remoteItemLocalAvailability: .init(remoteDownloadDataSources: supported ? [data] : []),
      remoteSourceConnectivityPolicy: policy
    ).resolve(item: item)
  }

  @Test("kavita books prepare a local file instead of opening an empty stream")
  func prepareBook() { #expect(decision(.KAVITA, .PDF) == .PrepareRemoteFile) }

  @Test("grimmory comics prepare a local file instead of opening an empty comic source")
  func prepareComic() { #expect(decision(.GRIMMORY, .CBR) == .PrepareRemoteFile) }

  @Test("remote comic page api formats still stream when online")
  func streamComic() { #expect(decision(.KAVITA, .CBZ) == .RemoteStream) }

  @Test("grimmory books still use remote read cache stream path when online")
  func streamBook() { #expect(decision(.GRIMMORY, .EPUB) == .RemoteStream) }

  @Test("offline downloaded remote file opens locally")
  func downloaded() {
    #expect(decision(.GRIMMORY, .CBZ, .Offline, stored: true) == .DownloadedRemoteFile)
  }

  // The real server-backed "offline cached readable file opens locally where supported" is line 43.
  @Test func addedOfflineReadCacheUsesMatchingSourceOnly() {
    struct Cache: RemoteDocumentReadCache {
      let book: ReadableItem
      func hasCachedDocument(_ item: ReadableItem) -> Bool { item == book }
    }
    let item = readerRemoteItem(.GRIMMORY, .EPUB)
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.GRIMMORY)
    func resolve(_ source: SourceType) -> ReadableAccessDecision {
      ReadableAccessResolver(
        remoteItemLocalAvailability: .init(
          remoteDownloadDataSources: [], documentReadCaches: [source: Cache(book: item)]),
        remoteSourceConnectivityPolicy: policy
      ).resolve(item: item)
    }
    #expect(resolve(.GRIMMORY) == .DownloadedRemoteFile)
    #expect(resolve(.KAVITA) == .BlockedRemoteUnavailable(.GRIMMORY))
  }

  @Test("missing remote file is blocked while source is offline")
  func offline() { #expect(decision(.KAVITA, .PDF, .Offline) == .BlockedRemoteUnavailable(.KAVITA)) }

  @Test("missing stored remote file is blocked while source probe is checking")
  func checking() { #expect(decision(.KAVITA, .PDF, .Checking) == .BlockedRemoteUnavailable(.KAVITA)) }

  @Test("non streamable remote file without download support fails through preparation path")
  func unsupported() { #expect(decision(.KAVITA, .PDF, supported: false) == .PrepareRemoteFile) }
}

func readerRemoteItem(_ source: SourceType, _ format: FormatType, title: String = "Remote Item")
  -> ReadableItem
{
  .init(
    id: source.remoteItemId("item-1"), sourceType: source, libraryId: source.remoteLibraryId("library-1"),
    remoteId: "item-1", title: title, format: format)
}
