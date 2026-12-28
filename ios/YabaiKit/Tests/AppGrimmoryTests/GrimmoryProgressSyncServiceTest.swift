import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppGrimmory

struct GrimmoryProgressSyncServiceTest {
  private let reader = GrimmoryTestReaderSessionStore()
  private let item = grimmoryItem("book-1")
  private func service(_ api: RecordingGrimmoryApi) -> GrimmoryProgressSyncService {
    GrimmoryProgressSyncService(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api },
      grimmoryCredentialStore: FakeGrimmoryCredentialStore(
        .init(
          displayName: "Home Grimmory",
          baseUrl: "https://grimmory.example", username: "reader", accessToken: "access-token",
          refreshToken: "refresh-token")),
      readerSessionStore: reader)
  }

  private func save(
    _ item: ReadableItem, _ percent: Double = 0.5, at time: Int64 = 10, finished: Bool = false,
    reset: Bool = false
  ) {
    reader.saveProgress(
      item: item, locator: .init(locatorType: .PERCENT, percent: percent),
      isFinished: finished, isExplicitUnreadReset: reset, syncState: .DIRTY,
      updatedAtEpochMillis: time)
  }

  @Test func editDuringGrimmoryPreflightSkipsStaleUnreadReset() async throws {
    save(item, 0, reset: true)
    let api = RecordingGrimmoryApi()
    api.beforeBookResponse.withLock { hook in
      hook = { save(item, 0.8, at: 20) }
    }
    let failures = try await service(api).pushPendingProgress(items: [item])
    #expect(failures.isEmpty)
    #expect(api.requestedBookIds == ["book-1"])
    #expect(api.resetProgressBookIds.isEmpty)
    #expect(reader.getProgress(item: item)?.percent == 0.8)
    #expect(reader.getProgress(item: item)?.syncState == .DIRTY)
  }

  @Test("push pending progress only uploads items with remote Grimmory ids")
  func pushPendingProgressOnlyUploadsItemsWithRemoteGrimmoryIds() async throws {
    let active = grimmoryItem("active-book")
    let orphan = grimmoryItem(nil, id: "orphan-book")
    save(active, 0.55)
    save(orphan, 0.25, at: 20)
    let api = RecordingGrimmoryApi()
    _ = try await service(api).pushPendingProgress(items: [active, orphan])
    #expect(api.progressUpdates.map(\.bookId) == ["active-book"])
    #expect(reader.getProgress(item: active)?.syncState == .CLEAN)
    #expect(reader.getProgress(item: orphan)?.syncState == .DIRTY)
  }

  @Test("push keeps a Grimmory copy read later on another device instead of the queued save")
  func pushKeepsAGrimmoryCopyReadLaterOnAnotherDeviceInsteadOfTheQueuedSave() async throws {
    save(item, 0.2, at: 1_000_000)
    let api = RecordingGrimmoryApi(
      entry: .init(
        item: item,
        progress: .init(
          itemId: item.id,
          locatorType: .PERCENT, percent: 0.6, updatedAtEpochMillis: 1_000_000 + 10 * 60_000)))
    _ = try await service(api).pushPendingProgress(items: [item])
    #expect(api.progressUpdates.isEmpty)
    let kept = try #require(reader.getProgress(item: item))
    #expect(kept.percent == 0.6)
    #expect(kept.syncState == .CLEAN)
  }

  @Test("sync item ignores grimmory item without remote id")
  func syncItemIgnoresGrimmoryItemWithoutRemoteId() async throws {
    let orphan = grimmoryItem(nil, id: "orphan-book")
    let remote = grimmoryItem("orphan-book")
    let api = RecordingGrimmoryApi(
      entry: .init(
        item: remote,
        progress: .init(
          itemId: remote.id,
          locatorType: .PERCENT, percent: 0.9, updatedAtEpochMillis: 50)))
    try await service(api).syncItem(item: orphan)
    #expect(api.requestedBookIds.isEmpty)
    #expect(reader.getProgress(item: orphan) == nil)
  }

  @Test("sync item does not let remote unread reset clear dirty local progress")
  func syncItemDoesNotLetRemoteUnreadResetClearDirtyLocalProgress() async throws {
    save(item)
    let api = RecordingGrimmoryApi(
      entry: .init(item: item, progress: nil, isExplicitUnreadReset: true))
    try await service(api).syncItem(item: item)
    let snapshot = try #require(reader.getProgress(item: item))
    #expect(snapshot.syncState == .DIRTY)
    #expect(snapshot.percent == 0.5)
  }

  @Test("failed Grimmory upload does not strand progress in syncing state")
  func failedGrimmoryUploadDoesNotStrandProgressInSyncingState() async throws {
    save(item)
    let api = RecordingGrimmoryApi(updateError: GrimmoryError("boom"))
    _ = try await service(api).pushPendingProgress(items: [item])
    #expect(reader.getProgress(item: item)?.syncState == .FAILED)
    #expect(reader.getProgress(item: item)?.syncState != .SYNCING)
  }

  @Test("newer local progress is not marked failed after Grimmory upload error")
  func newerLocalProgressIsNotMarkedFailedAfterGrimmoryUploadError() async throws {
    save(item)
    let api = RecordingGrimmoryApi(updateError: GrimmoryError("boom")) { save(item, 0.75, at: 20) }
    _ = try await service(api).pushPendingProgress(items: [item])
    let snapshot = try #require(reader.getProgress(item: item))
    #expect(snapshot.percent == 0.75)
    #expect(snapshot.syncState == .DIRTY)
    #expect(snapshot.updatedAtEpochMillis == 20)
  }

  @Test("finished Grimmory progress uploads explicit finished state")
  func finishedGrimmoryProgressUploadsExplicitFinishedState() async throws {
    save(item, 1, at: 123, finished: true)
    let api = RecordingGrimmoryApi()
    _ = try await service(api).pushPendingProgress(items: [item])
    let update = try single(api.progressUpdates)
    #expect(update.isFinished)
    #expect(update.updatedAtEpochMillis == 123)
    #expect(abs(update.percent - 1) <= 0.0001)
    #expect(reader.getProgress(item: item)?.syncState == .CLEAN)
  }

  @Test("unread reset Grimmory progress uses reset endpoint")
  func unreadResetGrimmoryProgressUsesResetEndpoint() async throws {
    save(item, 0, at: 456, reset: true)
    let api = RecordingGrimmoryApi()
    _ = try await service(api).pushPendingProgress(items: [item])
    #expect(api.progressUpdates.isEmpty)
    #expect(api.resetProgressBookIds == ["book-1"])
    #expect(reader.getProgress(item: item) == nil)
  }

  @Test("cancelled Grimmory upload rethrows without marking progress failed")
  func cancelledGrimmoryUploadRethrowsWithoutMarkingProgressFailed() async throws {
    save(item)
    let api = RecordingGrimmoryApi(updateError: CancellationError())
    await #expect(throws: CancellationError.self) {
      try await service(api).pushPendingProgress(items: [item])
    }
    let snapshot = try #require(reader.getProgress(item: item))
    #expect(snapshot.syncState == .DIRTY)
  }

  @Test("pdf progress upload converts zero based local page to one based Grimmory page")
  func pdfProgressUploadConvertsZeroBasedLocalPageToOneBasedGrimmoryPage() throws {
    let pdf = grimmoryItem("pdf-book", format: .PDF)
    let snapshot = ReaderProgressSnapshot(
      itemId: pdf.id, locatorType: .PAGE, page: 4, percent: 0.5, syncState: .DIRTY,
      updatedAtEpochMillis: 20)
    let update = try #require(snapshot.toGrimmoryProgressUpdate(item: pdf))
    #expect(update.bookType == "PDF")
    #expect(update.positionData == "5")
    #expect(abs(update.percent - 0.5) <= 0.0001)
  }

  @Test("comic progress upload sends one based page and percent from the page count")
  func comicProgressUploadSendsOneBasedPageAndPercentFromThePageCount() throws {
    let comic = grimmoryItem("comic-book", format: .CBZ, pageCount: 20)
    let snapshot = ReaderProgressSnapshot(
      itemId: comic.id, locatorType: .PAGE, page: 4, syncState: .DIRTY, updatedAtEpochMillis: 20)
    let update = try #require(snapshot.toGrimmoryProgressUpdate(item: comic))
    #expect(update.positionData == "5")
    #expect(abs(update.percent - 0.25) <= 0.0001)
  }

  @Test func fixRound1SyncCompletesImmediatelyWithoutSession() {
    let subject: any SourceProgressSync = GrimmoryProgressSyncService(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in RecordingGrimmoryApi() },
      grimmoryCredentialStore: FakeGrimmoryCredentialStore(), readerSessionStore: reader)
    #expect(subject.completesSyncImmediately(item: item))
  }

  @Test func fixRound1SyncCompletesImmediatelyWithoutRemoteId() {
    let subject: any SourceProgressSync = service(RecordingGrimmoryApi())
    #expect(subject.completesSyncImmediately(item: grimmoryItem(nil)))
  }

  @Test func fixRound1SyncNeedsIOWithSessionAndRemoteId() {
    let subject: any SourceProgressSync = service(RecordingGrimmoryApi())
    #expect(!subject.completesSyncImmediately(item: item))
  }

  @Test func addedURLCancellationLeavesUploadDirty() async {
    save(item)
    let api = RecordingGrimmoryApi(updateError: URLError(.cancelled))
    await #expect(throws: CancellationError.self) {
      try await service(api).pushPendingProgress(items: [item])
    }
    #expect(reader.getProgress(item: item)?.syncState == .DIRTY)
  }
}

private func grimmoryItem(
  _ remoteId: String?, id: String? = nil, format: FormatType = .EPUB, pageCount: Int? = nil
) -> ReadableItem {
  let key = id ?? remoteId.map { SourceType.GRIMMORY.remoteItemId($0) } ?? "missing-remote-id"
  return ReadableItem(
    id: key, sourceType: .GRIMMORY, libraryId: SourceType.GRIMMORY.remoteLibraryId("books"),
    remoteId: remoteId, remoteFileId: remoteId.map { "\($0)-file" },
    remoteFileType: format.rawValue,
    title: remoteId ?? key, format: format, pageCount: pageCount)
}

private final class RecordingGrimmoryApi: StubGrimmoryApi {
  let beforeBookResponse = Mutex<@Sendable () -> Void>({})
  private let entry: GrimmoryBookCatalogEntry?
  private let updateError: (any Error)?
  private let beforeUpdateThrows: @Sendable () -> Void
  private let calls = Mutex(
    (updates: [GrimmoryProgressUpdate](), resets: [String](), requests: [String]()))
  var progressUpdates: [GrimmoryProgressUpdate] { calls.withLock { $0.updates } }
  var resetProgressBookIds: [String] { calls.withLock { $0.resets } }
  var requestedBookIds: [String] { calls.withLock { $0.requests } }
  init(
    entry: GrimmoryBookCatalogEntry? = nil, updateError: (any Error)? = nil,
    beforeUpdateThrows: @escaping @Sendable () -> Void = {}
  ) {
    self.entry = entry
    self.updateError = updateError
    self.beforeUpdateThrows = beforeUpdateThrows
  }
  func getBookEntry(accessToken: String, bookId: String) async throws -> GrimmoryBookCatalogEntry? {
    calls.withLock { $0.requests.append(bookId) }
    beforeBookResponse.withLock { $0 }()
    return entry?.item.remoteId == bookId ? entry : nil
  }
  func updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) async throws {
    beforeUpdateThrows()
    if let updateError { throw updateError }
    calls.withLock { $0.updates.append(progress) }
  }
  func resetBookProgress(accessToken: String, bookId: String) async throws {
    beforeUpdateThrows()
    if let updateError { throw updateError }
    calls.withLock { $0.resets.append(bookId) }
  }
}

extension GrimmoryProgressSyncServiceTest {
  @Test func pushStoresRotationBeforeCancelledRetry() async throws {
    save(item)
    let store = FakeGrimmoryCredentialStore(savedGrimmorySession())
    let api = RenewingApi(cancelRetry: true, duringRefresh: {})
    let service = GrimmoryProgressSyncService(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api },
      grimmoryCredentialStore: store, readerSessionStore: reader)
    await #expect(throws: CancellationError.self) { try await service.pushPendingProgress(items: [item]) }
    #expect(store.sessionFlow.value?.accessToken == "fresh")
    #expect(store.sessionFlow.value?.refreshToken == "rotated")
  }

  @Test func renewalKeepsNetworkChange() async throws {
    let saved = savedGrimmorySession().copy {
      $0.backupBaseUrl = "https://backup.example"
      $0.activeBaseUrl = $0.backupBaseUrl
    }
    let store = FakeGrimmoryCredentialStore(saved)
    let api = RenewingApi {
      try await SourceSessionServerAddressPreference(store: store) { current in
        current.copy { $0.activeBaseUrl = nil }
      }.preferPrimaryAddresses()
    }
    _ = try await GrimmoryRemoteSourceHealthCheck(
      grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in api }, grimmoryCredentialStore: store
    ).check()
    #expect(store.sessionFlow.value?.accessToken == "fresh")
    #expect(store.sessionFlow.value?.refreshToken == "rotated")
    #expect(store.sessionFlow.value?.activeBaseUrl == nil)
  }

  @Test(arguments: [true, false])
  func lateRenewalCannotRestorePreviousSignIn(health: Bool) async throws {
    let old = savedGrimmorySession()
    let replacement = old.copy {
      if health { $0.username = "other" } else { $0.baseUrl = "https://other.example" }
      $0.accessToken = "replacement"
    }
    let store = FakeGrimmoryCredentialStore(old)
    let api = RenewingApi { try await store.save(session: replacement) }
    let factory = ClosureGrimmoryApiFactory { _ in api }
    if health {
      _ = try await GrimmoryRemoteSourceHealthCheck(
        grimmoryApiFactory: factory, grimmoryCredentialStore: store).check()
    } else {
      save(item)
      _ = try await GrimmoryProgressSyncService(
        grimmoryApiFactory: factory, grimmoryCredentialStore: store, readerSessionStore: reader
      ).pushPendingProgress(items: [item])
    }
    #expect(store.sessionFlow.value == replacement)
  }
}

private struct RenewingApi: StubGrimmoryApi {
  var cancelRetry = false
  let duringRefresh: @Sendable () async throws -> Void
  func refreshSession(refreshToken: String) async throws -> GrimmorySession {
    try await duringRefresh()
    return .init(accessToken: "fresh", refreshToken: "rotated")
  }
  func getBookEntry(accessToken: String, bookId: String) async throws -> GrimmoryBookCatalogEntry? {
    if accessToken != "fresh" { throw GrimmoryUnauthorizedException() }
    if cancelRetry { throw CancellationError() }
    return nil
  }
  func updateProgress(accessToken: String, progress: GrimmoryProgressUpdate) async throws {}
}
