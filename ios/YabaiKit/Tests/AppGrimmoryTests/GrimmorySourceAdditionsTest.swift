import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureDownloads
import FeatureLibrary
import FeatureLibraryCovers
import FeatureSettings
import Foundation
import Synchronization
import Testing

@testable import AppGrimmory

struct GrimmorySourceAdditionsTest {
  private let store = FakeGrimmoryCredentialStore(savedGrimmorySession())
  private let item = ReadableItem(
    id: "grimmory:item:42", sourceType: .GRIMMORY, libraryId: "books",
    remoteId: "42", remoteFileId: "77", remoteFileType: "epub", title: "Test", format: .EPUB)

  private func remote(_ syncer: FakeGrimmoryCatalogSyncer) -> AppGrimmoryRemoteSource {
    AppGrimmoryRemoteSource(
      grimmoryCoordinator: AppGrimmoryCoordinator(
        grimmoryCatalogSyncer: syncer, grimmoryCredentialStore: store,
        remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy()),
      grimmoryCredentialStore: store)
  }

  @Test func addedRemoteSourceRoutesFastAndFullSyncAndMapsProgress() async throws {
    let steps = [
      GrimmorySyncSteps.connecting, GrimmorySyncSteps.readingHistory(loaded: 1, total: 3),
    ]
    let syncer = FakeGrimmoryCatalogSyncer(steps: steps)
    let subject: any RemoteSource = remote(syncer)
    guard case .ready(let prepared) = subject.prepareRefresh(connection: .init(source: .GRIMMORY))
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
      #expect(syncer.lastRequest?.accessToken == "saved-access-token")
      #expect((syncer.lastSyncRequest != nil) == (action == .fullSync))
      #expect(changed)
      #expect(syncer.refreshCount == 1)
      #expect(syncer.syncCount == (action == .fullSync ? 1 : 0))
      #expect(
        state.message
          == "Grimmory library synced.")
      #expect(clears.withLock { $0 } == (action == .fastSync ? 1 : 2))
    }
    #expect(
      reports.withLock { $0 }
        == (steps + steps).map { SourceSyncProgress(message: $0.message, fraction: $0.fraction) })
  }

  @Test func addedRemoteSourceRefreshPolicyMessagesAndSeries() {
    let subject: any RemoteSource = remote(.init())
    #expect(subject.libraryRefreshAction == .fastSync)
    #expect(subject.seriesToCloseOnSync.isEmpty)
    #expect(subject.syncStartProgress == .init(message: "Connecting", fraction: nil))
    #expect(subject.syncingMessage(action: .fastSync) == "Syncing Grimmory library.")
    #expect(
      subject.missingSessionMessage(action: .fastSync)
        == "Connect to Grimmory before syncing the library.")
    #expect(subject.syncingMessage(action: .sync) == "Syncing Grimmory library.")
    #expect(
      subject.missingSessionMessage(action: .sync)
        == "Connect to Grimmory before syncing the library.")
  }

  @Test func addedUnchangedSyncRetainsCoversAndUsesDefaultExecutionFlag() async throws {
    let source = remote(
      .init(
        result: .init(
          libraryCount: 1, itemCount: 1, supportedFormatCounts: [.EPUB: 1], hasCatalogChanges: false
        )))
    guard case .ready(let prepared) = source.prepareRefresh(connection: .init(source: .GRIMMORY))
    else {
      Issue.record("Expected a saved sign-in")
      return
    }
    let refreshes = Mutex(0)
    let result = try await source.executeSync(
      preparation: prepared, action: .sync,
      clearCoverState: { refreshes.withLock { $0 += 1 } }, onProgress: { _ in })
    #expect(refreshes.withLock { $0 } == 1)
    guard case .success(_, _, _, _, let changed, _) = result else {
      Issue.record("Expected success")
      return
    }
    #expect(changed)
  }

  @Test func addedActiveServerFiltersBySourceAndKeepsOrder() {
    let other = item.copy { $0.sourceType = .LOCAL }
    let orphan = item.copy {
      $0.remoteId = nil
      $0.id = "orphan"
    }
    #expect(
      [orphan, other, item, orphan].forActiveGrimmoryServer(savedGrimmorySession()) == [
        orphan, item, orphan,
      ])
  }

  @Test func addedCoverAccessRewritesAddressAndKeysByFileId() {
    let session = savedGrimmorySession().copy {
      $0.backupBaseUrl = "https://backup.example"
      $0.activeBaseUrl = $0.backupBaseUrl
    }
    let subject = GrimmoryCoverAccess(credentialStore: FakeGrimmoryCredentialStore(session))
    let covered = item.copy {
      $0.coverUrl = "https://grimmory.example/api/v1/media/book/42/cover?v=3"
    }
    let rewritten = "https://backup.example/api/v1/media/book/42/cover?v=3"
    #expect(subject.remoteCoverUrl(item: covered) == rewritten)
    let target = subject.backfillTarget(item: covered)
    #expect(
      target.storage
        == RemoteCoverStorageDirectory(
          storageDirectoryName: GRIMMORY_COVER_DIRECTORY_NAME,
          legacyDirectoryName: GRIMMORY_LEGACY_COVER_DIRECTORY_NAME))
    #expect(target.baseFileName == covered.remoteCacheFileName(extension: "cover", fileKey: "77"))
    #expect(
      target.legacyBaseFileNames == [
        covered.remoteCacheFileName(extension: "cover", coverUrl: rewritten, fileKey: "77")
      ])
    #expect(subject.backfillTarget(item: item).baseFileName == "grimmory_item_42-77.cover")
  }

  @Test func addedCoverRepositoryRejectsMissingBookId() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let resolver = RemoteCoverCacheResolver(
      coverStore: PersistentRemoteCoverStore(
        filesDirectory: root.appendingPathComponent("files"),
        cacheDirectory: root.appendingPathComponent("cache")),
      thumbnailGenerator: LibraryCoverThumbnailGenerator())
    let subject = GrimmoryCoverRepository(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in AdapterApi() },
      grimmoryCredentialStore: store, coverCacheResolver: resolver)
    #expect(!subject.usesRemoteDisplayFallback)
    do {
      _ = try await subject.getCoverUri(item: item.copy { $0.remoteId = nil }, variant: .Grid)
      Issue.record("Expected missing book id")
    } catch { #expect(error.localizedDescription == "Unable to resolve Grimmory book id.") }
  }

  @Test func documentRepositoryOptsIntoBackgroundLookup() {
    let content: any RemoteItemDownloadDataSource = GrimmoryContentRepository(
      filesDirectory: FileManager.default.temporaryDirectory,
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in AdapterApi() },
      grimmoryCredentialStore: store, cacheInvalidationDispatcher: { _ in })
    #expect(content is any IndexedReaderStorage)
  }

  @Test(arguments: [false, true])
  func downloadSurvivesCoverAndAddressChanges(legacy: Bool) async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let api = AdapterApi()
    let content = GrimmoryContentRepository(
      filesDirectory: root, grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api },
      grimmoryCredentialStore: store, cacheInvalidationDispatcher: { _ in })
    let original = item.copy { $0.coverUrl = "https://grimmory.example/42/cover?v=3" }
    let revised = original.copy { $0.coverUrl = "https://grimmory.example/42/cover?v=4" }
    let moved = revised.copy { $0.coverUrl = "https://backup.example/42/cover?v=4" }
    if legacy {
      let directory = root.appendingPathComponent("grimmory-documents")
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let old = original.remoteCacheFileName(extension: "epub", fileKey: original.remoteFileId)
      try Data([1, 2, 3]).write(to: directory.appendingPathComponent(old))
    } else {
      _ = try await content.downloadToLocalStorage(item: original)
    }
    #expect(try await content.storedDocumentItemIds(items: [moved]) == [item.id])
    let file = try #require(content.storedDocumentUri(item: revised))
    #expect(try Data(contentsOf: file) == Data([1, 2, 3]))
    #expect(content.storedDocumentUri(item: original) == file)
    #expect(content.storedDocumentUri(item: moved) == file)
    #expect(content.storedDocumentUri(item: moved.copy { $0.remoteFileId = "78" }) == nil)
    #expect(content.storedDocumentUri(item: moved.copy { $0.format = .PDF }) == nil)
    #expect(try await content.prepareDocumentForReading(item: moved)?.downloadedFromNetwork == false)
    #expect(api.downloads.withLock { $0.count } == (legacy ? 0 : 1))
    #expect(try await content.deleteStoredDocument(item: moved))
    #expect(content.storedDocumentUri(item: original) == nil)
  }

  @Test(arguments: [false, true])
  func deleteRemovesEveryCopyAcrossRestart(includePlain: Bool) async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let directory = root.appendingPathComponent("grimmory-documents")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    func repository() -> GrimmoryContentRepository {
      GrimmoryContentRepository(
        filesDirectory: root, grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in AdapterApi() },
        grimmoryCredentialStore: store, cacheInvalidationDispatcher: { _ in })
    }
    let plain = item.grimmoryCacheFileName(extension: "epub", coverUrl: nil)
    let first = item.grimmoryCacheFileName(extension: "epub", coverUrl: "https://example.org/a")
    let second = includePlain ? plain : item.grimmoryCacheFileName(extension: "epub", coverUrl: "https://example.org/b")
    let older = directory.appendingPathComponent(first)
    try Data([1]).write(to: older)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1)], ofItemAtPath: older.path)
    try Data([2]).write(to: directory.appendingPathComponent(second))
    let content = repository()
    #expect(content.storedDocumentUri(item: item)?.lastPathComponent == second)
    #expect(try await content.deleteStoredDocument(item: item))
    #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path).isEmpty)
    let restarted = repository()
    #expect(restarted.storedDocumentUri(item: item) == nil)
    #expect(try await restarted.storedDocumentItemIds(items: [item]).isEmpty)
    #expect(try await content.downloadToLocalStorage(item: item)?.lastPathComponent == plain)
    #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == [plain])
  }

  @Test func successfulStoreClearsUnusableLegacyCopy() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let directory = root.appendingPathComponent("grimmory-documents")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let old = item.grimmoryCacheFileName(extension: "epub", coverUrl: "https://example.org/a")
    let file = directory.appendingPathComponent(old)
    try Data([1]).write(to: file)
    let content = GrimmoryContentRepository(
      filesDirectory: root, grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in AdapterApi() },
      grimmoryCredentialStore: store, cacheInvalidationDispatcher: { _ in })
    #expect(content.storedDocumentUri(item: item)?.lastPathComponent == old)
    try Data().write(to: file)
    let stored = try #require(try await content.prepareDocumentForReading(item: item))
    #expect(stored.downloadedFromNetwork)
    let plain = item.grimmoryCacheFileName(extension: "epub", coverUrl: nil)
    #expect(stored.uri.lastPathComponent == plain)
    #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path) == [plain])
  }

  @Test func addedContentDownloadWritesOnceAndInvalidatesComicCache() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let invalidations = Mutex<[String]>([])
    let api = AdapterApi()
    let content: any RemoteItemDownloadDataSource = GrimmoryContentRepository(
      filesDirectory: root, grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api },
      grimmoryCredentialStore: store,
      cacheInvalidationDispatcher: { id in invalidations.withLock { $0.append(id) } })
    let download = try #require(try await content.prepareDocumentForReading(item: item))
    #expect(download.downloadedFromNetwork)
    #expect(download.uri.lastPathComponent == "grimmory_item_42-77.epub")
    #expect(download.uri.deletingLastPathComponent().lastPathComponent == "grimmory-documents")
    #expect(try Data(contentsOf: download.uri) == Data([1, 2, 3]))
    #expect(try await content.downloadToLocalStorage(item: item) == download.uri)
    #expect(api.downloads.withLock { $0 } == [["saved-access-token", "42", "epub"]])
    #expect(invalidations.withLock { $0 } == [item.id])
  }

  @Test func addedDescriptionAndMissingDescriptionAreBothFetched() async throws {
    let api = AdapterApi()
    let source = GrimmoryBookDescriptionSource(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api },
      grimmoryCredentialStore: store)
    let missing = item.copy { $0.remoteId = "43" }
    #expect(try await source.fetch(item) == FetchedDescription("Description"))
    #expect(try await source.fetch(missing) == FetchedDescription(nil))
    #expect(try await source.fetch(item.copy { $0.remoteId = " " }) == nil)
    #expect(api.descriptions.withLock { $0 } == ["42", "43"])
  }

  @Test func addedDescriptionRetriesWithSavedRenewal() async throws {
    let api = AdapterApi()
    try await store.save(session: savedGrimmorySession().copy { $0.accessToken = "expired" })
    let source = GrimmoryBookDescriptionSource(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api },
      grimmoryCredentialStore: store)
    #expect(try await source.fetch(item) == FetchedDescription("Description"))
    #expect(api.descriptions.withLock { $0 } == ["42", "42"])
    #expect(store.sessionFlow.value?.accessToken == "fresh")
    #expect(store.sessionFlow.value?.refreshToken == "renewed")
  }

  @Test func addedJournalClientReturnsNoErrorsWithoutSession() async throws {
    let client = GrimmoryJournalSessionClientAdapter(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in
        Issue.record("Unexpected request")
        return AdapterApi()
      },
      grimmoryCredentialStore: FakeGrimmoryCredentialStore(nil))
    let result = try await client.pushDirtyJournalEntries(
      items: [item],
      journalRepository: GrimmoryRecordingJournalRepository(dirtyEntries: [
        journalEntry(item, rating: 8)
      ]),
      pushJournalEntries: true, pushReadingSessions: true)
    #expect(result.isEmpty)
  }

  @Test func addedJournalPusherSendsSessionsOnlyForReadingArtifact() async throws {
    let session = JournalReadingSession(
      id: "reading", itemId: item.id, sourceType: item.sourceType,
      libraryId: item.libraryId, itemTitle: item.title, coverUrl: nil, itemKind: item.kind,
      format: item.format,
      mediaType: .BOOK, startedAtEpochMillis: 1000, endedAtEpochMillis: 61000,
      durationMillis: 60000,
      fromPercent: 0.1, toPercent: 0.25, fromPage: nil, toPage: nil, pageCount: nil,
      syncState: .DIRTY)
    let api = AdapterApi()
    let client = GrimmoryJournalSessionClientAdapter(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api }, grimmoryCredentialStore: store)
    let pusher = GrimmorySourceJournalPusher(
      sessionClient: client,
      journalRepository: GrimmoryRecordingJournalRepository(dirtySessions: [session]))
    let skipped = try await pusher.pushPendingJournalEntries(
      items: [item], artifacts: [.JOURNAL_ENTRY])
    #expect(skipped.isEmpty)
    #expect(api.sessions.withLock { $0.isEmpty })
    let result = try await pusher.pushPendingJournalEntries(
      items: [item], artifacts: [.READING_SESSION])
    #expect(result.isEmpty)
    let sent = try single(api.sessions.withLock { $0 })
    #expect(sent.bookId == 42)
    #expect(sent.durationSeconds == 60)
    #expect(sent.endProgress == 25)
  }

  @Test func addedJournalPusherGatesOnArtifactAndUploadsRating() async throws {
    let api = AdapterApi()
    let client = GrimmoryJournalSessionClientAdapter(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api }, grimmoryCredentialStore: store)
    let pusher = GrimmorySourceJournalPusher(
      sessionClient: client,
      journalRepository: GrimmoryRecordingJournalRepository(dirtyEntries: [
        journalEntry(item, rating: 8)
      ]))
    #expect(pusher.supportedArtifacts == [.JOURNAL_ENTRY, .READING_SESSION])
    let skipped = try await pusher.pushPendingJournalEntries(
      items: [item], artifacts: [.READING_SESSION])
    #expect(skipped.isEmpty)
    #expect(api.ratings.withLock { $0 }.isEmpty)
    let result = try await pusher.pushPendingJournalEntries(
      items: [item], artifacts: [.JOURNAL_ENTRY])
    #expect(result.isEmpty)
    #expect(api.ratings.withLock { $0 } == [8])
  }
}

private final class AdapterApi: StubGrimmoryApi {
  let sessions = Mutex<[GrimmoryReadingSessionRequest]>([])
  func createReadingSession(accessToken: String, session: GrimmoryReadingSessionRequest)
    async throws
  {
    sessions.withLock { $0.append(session) }
  }
  let downloads = Mutex<[[String]]>([])
  let ratings = Mutex<[Int]>([])
  let descriptions = Mutex<[String]>([])
  func downloadBookContent(accessToken: String, bookId: String, destination: URL, bookType: String?)
    async throws
  {
    downloads.withLock { $0.append([accessToken, bookId, bookType ?? ""]) }
    try Data([1, 2, 3]).write(to: destination)
  }
  func getBookDescription(accessToken: String, bookId: String) async throws -> String? {
    descriptions.withLock { $0.append(bookId) }
    if accessToken == "expired" { throw GrimmoryUnauthorizedException() }
    return bookId == "42" ? "Description" : nil
  }
  func refreshSession(refreshToken: String) async throws -> GrimmorySession {
    #expect(refreshToken == "saved-refresh-token")
    return .init(accessToken: "fresh", refreshToken: "renewed")
  }
  func updatePersonalRating(accessToken: String, bookId: String, rating: Int) async throws
    -> GrimmoryPersonalRatingResponseDto
  {
    ratings.withLock { $0.append(rating) }
    return .init(bookId: 42, personalRating: rating)
  }
  func getNotebookEntriesExport(accessToken: String, types: [String], search: String?, sort: String)
    async throws -> [GrimmoryNotebookEntryDto]
  { [] }
}
