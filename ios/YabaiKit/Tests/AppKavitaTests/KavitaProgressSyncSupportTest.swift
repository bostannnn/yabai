import CoreModel
import DataKavita
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppKavita

struct KavitaProgressSyncSupportTest {
  @Test func staleKavitaUnreadResponseCannotClearPositionSettledDuringRequest() async throws {
    let item = kavitaCatalogItem()
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: 5), syncState: .DIRTY,
      updatedAtEpochMillis: 100)
    let api = RecordingKavitaApi(chapterInfo: .init())
    api.beforeProgressResponse.withLock { hook in
      hook = {
        store.saveProgress(
          item: item, locator: .init(locatorType: .PAGE, page: 5), syncState: .CLEAN,
          updatedAtEpochMillis: 100)
      }
    }
    let service = KavitaProgressSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      kavitaCredentialStore: FakeStore(savedKavitaSession()), readerSessionStore: store)
    try await service.syncItem(item: item)
    #expect(api.progressRequests == ["42"])
    #expect(store.getProgress(item: item)?.page == 5)
    #expect(store.getProgress(item: item)?.syncState == .CLEAN)
  }


  @Test("explicit unread reset uploads page zero and clears local progress")
  func explicitUnreadResetUploadsPageZeroAndClearsLocalProgress() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      title: "Chapter 42",
      format: FormatType.EPUB,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PERCENT,
        percent: 0.0
      ),
      isFinished: false,
      isExplicitUnreadReset: true,
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28)
    )

    try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    #expect(api.progressUpdates.count == 1)
    let checked = try single(api.progressUpdates).pageNum
    #expect(checked == 0)
    #expect(store.progressByItemIdFlow.value[item.id] == nil)
  }

  @Test("unbuildable Kavita progress update stays dirty for retry")
  func unbuildableKavitaProgressUpdateStaysDirtyForRetry() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      title: "Chapter 42",
      format: FormatType.EPUB,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PERCENT,
        percent: 1.0
      ),
      isFinished: true,
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(
        volumeId: 7,
        libraryId: 5,
        pages: 28
      )
    )

    try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    let snapshot = try #require(store.progressByItemIdFlow.value[item.id])
    #expect(api.progressUpdates.isEmpty)
    #expect(snapshot.syncState == SyncState.DIRTY)
    #expect(snapshot.isFinished)
  }

  @Test("newer local progress is not overwritten after Kavita upload completes")
  func newerLocalProgressIsNotOverwrittenAfterKavitaUploadCompletes() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      title: "Chapter 42",
      format: FormatType.EPUB,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PAGE,
        page: 3
      ),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28),
      beforeUpdateProgressReturns: {
        store.saveProgress(
          item: item,
          locator: ReaderLocator(
            locatorType: LocatorType.PAGE,
            page: 7
          ),
          syncState: SyncState.DIRTY,
          updatedAtEpochMillis: 456
        )
      }
    )

    try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    let snapshot = try #require(store.progressByItemIdFlow.value[item.id])
    #expect(snapshot.page == 7)
    #expect(snapshot.syncState == SyncState.DIRTY)
    #expect(snapshot.updatedAtEpochMillis == 456)
  }

  @Test("failed Kavita upload marks progress failed for retry")
  func failedKavitaUploadMarksProgressFailedForRetry() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      title: "Chapter 42",
      format: FormatType.EPUB,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PAGE,
        page: 3
      ),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28),
      updateError: KavitaError("boom")
    )

    try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    let snapshot = try #require(store.progressByItemIdFlow.value[item.id])
    #expect(snapshot.syncState == SyncState.FAILED)
    #expect(!snapshot.isFinished)
  }

  @Test("an unreachable server address hands the push to the backup address")
  func anUnreachableServerAddressHandsThePushToTheBackupAddress() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      title: "Chapter 42",
      format: FormatType.CBZ,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(locatorType: LocatorType.PAGE, page: 3),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let chapterInfo = KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28)

    let lanApi = RecordingKavitaApi(
      chapterInfo: chapterInfo, updateError: URLError(.cannotConnectToHost))
    let backupApi = RecordingKavitaApi(chapterInfo: chapterInfo)

    let result = try await runWithServerAddressFailover(
      baseUrl: "http://192.168.1.20:5000",
      backupBaseUrl: "https://kavita.example.com",
      activeBaseUrl: nil
    ) { baseUrl in
      let api = literalPrefix(baseUrl, "http://192.168.") ? lanApi : backupApi
      return try await pushDirtyKavitaProgress(
        api: api,
        tokens: KavitaRunTokens(
          api: api,
          initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
        items: [item],
        readerSessionStore: store,
        itemsAreWholeCatalog: false
      )
    }

    #expect(result.activeBaseUrl == "https://kavita.example.com")
    #expect(result.value.isEmpty)
    #expect(backupApi.progressUpdates.count == 1)
    #expect(store.progressByItemIdFlow.value[item.id]?.syncState == SyncState.CLEAN)
  }

  @Test("missing Kavita catalog item marks dirty progress clean without upload")
  func missingKavitaCatalogItemMarksDirtyProgressCleanWithoutUpload() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      title: "Chapter 42",
      format: FormatType.EPUB,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PAGE,
        page: 3
      ),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28)
    )

    let result = try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    let snapshot = try #require(store.progressByItemIdFlow.value[item.id])
    #expect(result.isEmpty)
    #expect(api.progressUpdates.isEmpty)
    #expect(api.chapterInfoRequests == 0)
    #expect(snapshot.syncState == SyncState.CLEAN)
  }

  @Test("pending flush leaves Kavita progress outside its batch dirty")
  func pendingFlushLeavesKavitaProgressOutsideItsBatchDirty() async throws {
    let flushedItem = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      remoteFileId: "7",
      remoteFileType: "12",
      title: "Chapter 42",
      format: FormatType.CBZ,
      pageCount: 28
    )
    let otherItem = flushedItem.copy {
      $0.id = "kavita:item:43"
      $0.remoteId = "43"
      $0.title = "Chapter 43"
    }
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: flushedItem,
      locator: ReaderLocator(locatorType: LocatorType.PAGE, page: 3),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 100
    )
    store.saveProgress(
      item: otherItem,
      locator: ReaderLocator(locatorType: LocatorType.PAGE, page: 9),
      syncState: SyncState.FAILED,
      updatedAtEpochMillis: 200
    )
    store.saveProgress(
      item: otherItem.copy {
        $0.id = "kavita:item:44"
        $0.remoteId = "44"
      },
      locator: ReaderLocator(locatorType: LocatorType.PERCENT, percent: 0.0),
      isExplicitUnreadReset: true,
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 300
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28)
    )

    let result = try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [flushedItem],
      readerSessionStore: store,
      itemsAreWholeCatalog: false
    )

    #expect(result.isEmpty)
    #expect(api.progressUpdates.map(\.chapterId) == [42])
    let progress = store.progressByItemIdFlow.value
    #expect(progress[flushedItem.id]?.syncState == SyncState.CLEAN)
    #expect(progress[otherItem.id]?.syncState == SyncState.FAILED)
    #expect(progress[otherItem.id]?.page == 9)
    let unreadReset = try #require(progress["kavita:item:44"])
    #expect(unreadReset.isExplicitUnreadReset)
    #expect(unreadReset.syncState == SyncState.DIRTY)
  }

  @Test("other sources' pending progress is left for their own sync")
  func otherSourcesPendingProgressIsLeftForTheirOwnSync() async throws {
    let grimmoryComic = ReadableItem(
      id: "grimmory:item:abc",
      sourceType: SourceType.GRIMMORY,
      libraryId: "grimmory:library:1",
      remoteId: "abc",
      title: "Grimmory Issue",
      format: FormatType.CBZ,
      pageCount: 20
    )
    let grimmoryItem = ReadableItem(
      id: "grimmory:item:7",
      sourceType: SourceType.GRIMMORY,
      libraryId: "grimmory:library:2",
      remoteId: "7",
      title: "Grimmory Book",
      format: FormatType.EPUB,
      pageCount: 0
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: grimmoryComic,
      locator: ReaderLocator(locatorType: LocatorType.PAGE, page: 5),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 100
    )
    store.saveProgress(
      item: grimmoryItem,
      locator: ReaderLocator(locatorType: LocatorType.PERCENT, percent: 0.0),
      isExplicitUnreadReset: true,
      syncState: SyncState.FAILED,
      updatedAtEpochMillis: 200
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28)
    )

    let result = try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    #expect(result.isEmpty)
    #expect(api.progressUpdates.isEmpty)
    #expect(store.progressByItemIdFlow.value[grimmoryComic.id]?.syncState == SyncState.DIRTY)
    let grimmoryReset = try #require(store.progressByItemIdFlow.value[grimmoryItem.id])
    #expect(grimmoryReset.isExplicitUnreadReset)
    #expect(grimmoryReset.syncState == SyncState.FAILED)
  }

  @Test("Kavita upload uses catalog ids without fetching chapter info")
  func KavitaUploadUsesCatalogIdsWithoutFetchingChapterInfo() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      remoteFileId: "7",
      remoteFileType: "12",
      title: "Chapter 42",
      format: FormatType.CBZ,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PAGE,
        page: 3
      ),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(
        volumeId: 99,
        seriesId: 99,
        libraryId: 99,
        pages: 99
      )
    )

    try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    let update = try single(api.progressUpdates)
    #expect(api.chapterInfoRequests == 0)
    #expect(update.libraryId == 5)
    #expect(update.seriesId == 12)
    #expect(update.volumeId == 7)
    #expect(update.chapterId == 42)
    #expect(update.pageNum == 3)
  }

  @Test("a server copy read later on another device is kept instead of the queued save")
  func aServerCopyReadLaterOnAnotherDeviceIsKeptInsteadOfTheQueuedSave() async throws {
    let item = kavitaCatalogItem()
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(locatorType: LocatorType.PAGE, page: 3),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: SAVED_AT_EPOCH_MILLIS
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(),

      serverProgress: KavitaProgressDto(
        chapterId: 42, pageNum: 10, lastModifiedUtc: "2026-04-07T06:10:00Z")
    )

    let failures = try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: false
    )

    #expect(failures.isEmpty)
    #expect(api.progressUpdates.isEmpty)
    let kept = try #require(store.progressByItemIdFlow.value[item.id])
    #expect(kept.page == 10)
    #expect(kept.syncState == SyncState.CLEAN)
  }

  @Test("the server copy of this device's last push does not beat its next save")
  func theServerCopyOfThisDevicesLastPushDoesNotBeatItsNextSave() async throws {
    let item = kavitaCatalogItem()
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(locatorType: LocatorType.PAGE, page: 3),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: SAVED_AT_EPOCH_MILLIS
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(),

      serverProgress: KavitaProgressDto(
        chapterId: 42, pageNum: 2, lastModifiedUtc: "2026-04-07T06:01:00Z")
    )

    try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: false
    )

    #expect(api.progressRequests == ["42"])
    let checked = try single(api.progressUpdates).pageNum
    #expect(checked == 3)
    #expect(store.progressByItemIdFlow.value[item.id]?.syncState == SyncState.CLEAN)
  }

  @Test("finished Kavita upload fetches chapter info when catalog page count is unknown")
  func finishedKavitaUploadFetchesChapterInfoWhenCatalogPageCountIsUnknown() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      remoteFileId: "7",
      remoteFileType: "12",
      title: "Chapter 42",
      format: FormatType.CBZ,
      pageCount: nil
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PAGE,
        page: 3
      ),
      isFinished: true,
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28)
    )

    try await pushDirtyKavitaProgress(
      api: api,
      tokens: KavitaRunTokens(
        api: api,
        initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
      items: [item],
      readerSessionStore: store,
      itemsAreWholeCatalog: true
    )

    let update = try single(api.progressUpdates)
    #expect(api.chapterInfoRequests == 1)
    #expect(update.pageNum == 28)
  }

  @Test("cancelled Kavita upload rethrows without marking progress failed")
  func cancelledKavitaUploadRethrowsWithoutMarkingProgressFailed() async throws {
    let item = ReadableItem(
      id: "kavita:item:42",
      sourceType: SourceType.KAVITA,
      libraryId: "kavita:library:5",
      remoteId: "42",
      title: "Chapter 42",
      format: FormatType.EPUB,
      pageCount: 28
    )
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item,
      locator: ReaderLocator(
        locatorType: LocatorType.PAGE,
        page: 3
      ),
      syncState: SyncState.DIRTY,
      updatedAtEpochMillis: 123
    )
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(volumeId: 7, seriesId: 12, libraryId: 5, pages: 28),
      updateError: CancellationError()
    )

    do {
      try await pushDirtyKavitaProgress(
        api: api,
        tokens: KavitaRunTokens(
          api: api,
          initial: KavitaSession(accessToken: "access-token", refreshToken: nil, apiKey: nil)),
        items: [item],
        readerSessionStore: store,
        itemsAreWholeCatalog: true
      )
      Issue.record("Expected CancellationError")
    } catch is CancellationError {
    }

    let snapshot = try #require(store.progressByItemIdFlow.value[item.id])
    #expect(snapshot.syncState == SyncState.DIRTY)
    #expect(!snapshot.isFinished)
  }

  @Test func fixRound1CancelledProgressUploadKeepsPendingSnapshotDirty() async throws {
    let item = kavitaCatalogItem()
    let store = KavitaTestReaderSessionStore()
    store.saveProgress(
      item: item, locator: ReaderLocator(locatorType: .PAGE, page: 3),
      syncState: .DIRTY, updatedAtEpochMillis: SAVED_AT_EPOCH_MILLIS)
    let pending = try #require(store.getProgress(item: item))
    let api = RecordingKavitaApi(
      chapterInfo: KavitaChapterInfoDto(), updateError: URLError(.cancelled))
    let tokens = KavitaRunTokens(
      api: api, initial: KavitaSession(accessToken: "access", refreshToken: nil, apiKey: nil))

    await #expect(throws: CancellationError.self) {
      try await pushDirtyKavitaProgress(
        api: api, tokens: tokens, items: [item], readerSessionStore: store,
        itemsAreWholeCatalog: false)
    }
    #expect(!Task.isCancelled)
    #expect(api.progressRequests == ["42"])
    #expect(api.chapterInfoRequests == 0)
    #expect(store.getProgress(item: item) == pending)
    #expect(store.getProgress(item: item)?.syncState == .DIRTY)
  }
}

private let SAVED_AT_EPOCH_MILLIS: Int64 = 1_775_541_600_000

func kavitaCatalogItem() -> ReadableItem {
  ReadableItem(
    id: "kavita:item:42", sourceType: .KAVITA, libraryId: "kavita:library:5",
    remoteId: "42", remoteFileId: "7", remoteFileType: "12", title: "Chapter 42", format: .CBZ,
    pageCount: 28)
}

final class RecordingKavitaApi: StubKavitaApi {
  let chapterInfo: KavitaChapterInfoDto
  let beforeUpdateProgressReturns: (@Sendable () async -> Void)?
  let updateError: (any Error)?
  let serverProgress: KavitaProgressDto
  private let updates = Mutex<[KavitaProgressUpdate]>([])
  private let requests = Mutex<[String]>([])
  let beforeProgressResponse = Mutex<@Sendable () -> Void>({})
  private let infoCount = Mutex(0)
  var progressUpdates: [KavitaProgressUpdate] { updates.withLock { $0 } }
  var progressRequests: [String] { requests.withLock { $0 } }
  var chapterInfoRequests: Int { infoCount.withLock { $0 } }

  init(
    chapterInfo: KavitaChapterInfoDto,
    beforeUpdateProgressReturns: (@Sendable () async -> Void)? = nil,
    updateError: (any Error)? = nil, serverProgress: KavitaProgressDto = KavitaProgressDto()
  ) {
    self.chapterInfo = chapterInfo
    self.beforeUpdateProgressReturns = beforeUpdateProgressReturns
    self.updateError = updateError
    self.serverProgress = serverProgress
  }

  func getProgress(accessToken: String, chapterId: String) async throws -> KavitaProgressDto {
    requests.withLock { $0.append(chapterId) }
    beforeProgressResponse.withLock { $0 }()
    return serverProgress
  }

  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  {
    infoCount.withLock { $0 += 1 }
    return chapterInfo
  }

  func updateProgress(accessToken: String, progress: KavitaProgressUpdate) async throws {
    if let updateError { throw updateError }
    updates.withLock { $0.append(progress) }
    await beforeUpdateProgressReturns?()
  }
}
