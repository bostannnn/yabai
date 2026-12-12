import AppCore
import CoreModel
import DataKavita
import DataRepository
import FeatureDownloads
import FeatureLibrary
import FeatureReaderComics
import FeatureReaderCore
import FeatureSettings
import Foundation
import Synchronization
import Testing

@testable import AppKavita

struct KavitaSourceAdditionsTest {
  private let store = FakeStore(savedKavitaSession())
  private let item = kavitaCatalogItem()

  private func remote(_ syncer: FakeKavitaCatalogSyncer) -> AppKavitaRemoteSource {
    AppKavitaRemoteSource(
      kavitaCoordinator: AppKavitaCoordinator(
        kavitaCatalogSyncer: syncer, kavitaCredentialStore: store,
        remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy()),
      kavitaCredentialStore: store)
  }

  @Test func addedRemoteSourceRoutesFastAndFullSyncAndMapsProgress() async throws {
    let steps = [KavitaSyncSteps.connecting, KavitaSyncSteps.readingHistory]
    let syncer = FakeKavitaCatalogSyncer(steps: steps)
    let subject: any RemoteSource = remote(syncer)
    guard case .ready(let prepared) = subject.prepareRefresh(connection: .init(source: .KAVITA))
    else {
      Issue.record("Expected a saved sign-in")
      return
    }
    let reports = Mutex<[SourceSyncProgress]>([])
    let clears = Mutex(0)
    for action in [ServerConnectionAction.fastSync, .fullSync] {
      let result = try await subject.executeSync(
        preparation: prepared, action: action, clearCoverState: { clears.withLock { $0 += 1 } },
        onProgress: { step in reports.withLock { $0.append(step) } })
      guard case .success(_, _, _, _, let changed, let state) = result else {
        Issue.record("Expected successful sync")
        return
      }
      #expect(syncer.lastFastSyncRequest?.accessToken == "saved-access-token")
      #expect((syncer.lastSyncRequest != nil) == (action == .fullSync))
      #expect(changed == (action == .fullSync))
      #expect(
        state.message
          == (action == .fastSync ? "Kavita fast sync complete." : "Kavita library synced."))
      #expect(clears.withLock { $0 } == (action == .fastSync ? 0 : 1))
    }
    #expect(
      reports.withLock { $0 }
        == (steps + steps).map { SourceSyncProgress(message: $0.message, fraction: $0.fraction) })
  }

  @Test func addedRemoteSourceRefreshPolicyMessagesAndSeries() {
    let subject: any RemoteSource = remote(.init())
    #expect(subject.libraryRefreshAction == .fastSync)
    #expect(subject.seriesToCloseOnSync == [.KAVITA])
    #expect(subject.syncStartProgress == .init(message: "Connecting", fraction: nil))
    #expect(subject.syncingMessage(action: .fastSync) == "Fast syncing Kavita library.")
    #expect(
      subject.missingSessionMessage(action: .fastSync)
        == "Connect to Kavita before fast syncing the library.")
    #expect(subject.syncingMessage(action: .sync) == "Syncing Kavita library.")
    #expect(
      subject.missingSessionMessage(action: .sync)
        == "Connect to Kavita before syncing the library.")
  }

  @Test func addedSavedSessionWithoutKeyRequiresPasswordForConnectAndRefresh() async throws {
    try await store.save(session: savedKavitaSession().copy { $0.apiKey = "  " })
    let source = remote(.init())
    let connection = RemoteSourceConnectionUiState(
      source: .KAVITA, baseUrl: "https://kavita.example", username: "reader")
    for input in [
      source.prepareConnect(connection: connection), source.prepareRefresh(connection: connection),
    ] {
      guard case .invalid(let state) = input else {
        Issue.record("Expected validation failure")
        return
      }
      #expect(state.isError)
      #expect(
        state.message
          == "Re-enter the Kavita password once to refresh the API key for covers and reading.")
    }
  }

  @Test func addedCancelledURLFastSyncDoesNotReturnAFailureOrSave() async throws {
    let source = remote(.init(failure: URLError(.cancelled)))
    guard case .ready(let prepared) = source.prepareRefresh(connection: .init(source: .KAVITA))
    else {
      Issue.record("Expected ready")
      return
    }
    await #expect(throws: CancellationError.self) {
      try await prepared.executeSync(
        action: .fastSync, clearCoverState: { Issue.record("Unexpected clear") },
        onProgress: { _ in })
    }
    #expect(store.saveCount == 0)
  }

  private func progressSync(_ credentials: FakeStore) -> any SourceProgressSync {
    KavitaProgressSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in RecordingKavitaApi(chapterInfo: .init()) },
      kavitaCredentialStore: credentials, readerSessionStore: KavitaTestReaderSessionStore())
  }

  @Test func fixRound1SyncCompletesImmediatelyWithoutSession() {
    #expect(progressSync(FakeStore(nil)).completesSyncImmediately(item: item))
  }

  @Test func fixRound1SyncCompletesImmediatelyWithoutRemoteId() {
    let orphan = item.copy { $0.remoteId = nil }
    #expect(progressSync(store).completesSyncImmediately(item: orphan))
  }

  @Test func fixRound1SyncNeedsIOWithSessionAndRemoteId() {
    #expect(!progressSync(store).completesSyncImmediately(item: item))
  }

  @Test func addedProgressPushSendsChapterAndCleansSnapshot() async throws {
    let reader = KavitaTestReaderSessionStore()
    reader.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: 5), syncState: .DIRTY,
      updatedAtEpochMillis: 123)
    let api = RecordingKavitaApi(chapterInfo: .init())
    let service = KavitaProgressSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api }, kavitaCredentialStore: store,
      readerSessionStore: reader)
    let failures = try await service.pushPendingProgress(items: [item])
    #expect(failures.isEmpty)
    #expect(api.progressUpdates.map(\.chapterId) == [42])
    #expect(api.progressUpdates.map(\.pageNum) == [5])
    #expect(reader.getProgress(item: item)?.syncState == .CLEAN)
  }

  @Test func addedProgressPullSavesRemotePageWithInjectedClock() async throws {
    let reader = KavitaTestReaderSessionStore()
    let api = RecordingKavitaApi(
      chapterInfo: .init(), serverProgress: .init(chapterId: 42, pageNum: 6))
    let service = KavitaProgressSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api }, kavitaCredentialStore: store,
      readerSessionStore: reader, nowEpochMillis: { 345 })
    try await service.syncItem(item: item)
    #expect(api.progressRequests == ["42"])
    #expect(reader.getProgress(item: item)?.page == 6)
    #expect(reader.getProgress(item: item)?.updatedAtEpochMillis == 345)
    #expect(reader.getProgress(item: item)?.syncState == .CLEAN)
  }

  @Test func addedContentDownloadWritesOnceAndInvalidatesComicCache() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let invalidations = Mutex<[String]>([])
    let dispatcher = DownloadedRemoteComicCacheInvalidationDispatcher()
    dispatcher.register { id in invalidations.withLock { $0.append(id) } }
    let api = AdapterApi()
    let content: any RemoteItemDownloadDataSource = KavitaContentRepository(
      filesDirectory: root, kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      kavitaCredentialStore: store, cacheInvalidationDispatcher: dispatcher)
    let download = try #require(try await content.prepareDocumentForReading(item: item))
    #expect(download.downloadedFromNetwork)
    #expect(download.uri.deletingLastPathComponent().lastPathComponent == "kavita-documents")
    #expect(try Data(contentsOf: download.uri) == Data([1, 2, 3]))
    #expect(try await content.downloadToLocalStorage(item: item) == download.uri)
    #expect(api.downloads.withLock { $0 } == [["saved-access-token", "42", "saved-api-key"]])
    #expect(invalidations.withLock { $0 } == [item.id])
  }

  @Test func addedDescriptionsCacheBothTextAndMissingSummary() async throws {
    let api = AdapterApi()
    let descriptions = KavitaBookDescriptionSource(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api }, kavitaCredentialStore: store)
    let missing = item.copy { $0.remoteFileType = "13" }
    for _ in 0..<2 {
      #expect(try await descriptions.fetch(item) == FetchedDescription("Series description"))
      #expect(try await descriptions.fetch(missing) == FetchedDescription(nil))
    }
    #expect(try await descriptions.fetch(item.copy { $0.remoteFileType = nil }) == nil)
    #expect(api.summaries.withLock { $0 } == ["12", "13"])
  }

  @Test func addedJournalClientReturnsNoErrorsWithoutSession() async throws {
    let client = KavitaJournalSessionClientAdapter(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in
        Issue.record("Unexpected request")
        return AdapterApi()
      },
      kavitaCredentialStore: FakeStore(nil))
    let result = try await client.pushDirtyJournalEntries(
      items: [item],
      journalRepository: KavitaRecordingJournalRepository(dirtyEntries: [
        journalEntry(item, rating: 8)
      ]),
      pushJournalEntries: true)
    #expect(result.isEmpty)
  }

  @Test func addedJournalPusherGatesOnArtifactAndUploadsRating() async throws {
    let api = AdapterApi()
    let client = KavitaJournalSessionClientAdapter(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api }, kavitaCredentialStore: store)
    let pusher = KavitaSourceJournalPusher(
      sessionClient: client,
      journalRepository: KavitaRecordingJournalRepository(dirtyEntries: [
        journalEntry(item, rating: 8)
      ]))
    #expect(pusher.supportedArtifacts == [.JOURNAL_ENTRY])
    let skipped = try await pusher.pushPendingJournalEntries(items: [item], artifacts: [])
    #expect(skipped.isEmpty)
    #expect(api.ratings.withLock { $0 }.isEmpty)
    let result = try await pusher.pushPendingJournalEntries(
      items: [item], artifacts: [.JOURNAL_ENTRY])
    #expect(result.isEmpty)
    #expect(api.ratings.withLock { $0 } == [4])
  }
}

private final class AdapterApi: StubKavitaApi {
  let downloads = Mutex<[[String?]]>([])
  let summaries = Mutex<[String]>([])
  let ratings = Mutex<[Float]>([])

  func downloadChapter(accessToken: String, chapterId: String, apiKey: String?, destination: URL)
    async throws
  {
    downloads.withLock { $0.append([accessToken, chapterId, apiKey]) }
    #expect(destination.pathExtension == "tmp")
    try Data([1, 2, 3]).write(to: destination)
  }

  func getSeriesSummary(accessToken: String, seriesId: String) async throws -> String? {
    summaries.withLock { $0.append(seriesId) }
    return seriesId == "12" ? "Series description" : nil
  }

  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  {
    .init(seriesId: 12)
  }

  func updateChapterRating(accessToken: String, seriesId: Int, chapterId: Int, rating: Float)
    async throws
  {
    #expect(accessToken == "saved-access-token")
    #expect(seriesId == 12)
    #expect(chapterId == 42)
    ratings.withLock { $0.append(rating) }
  }
}
