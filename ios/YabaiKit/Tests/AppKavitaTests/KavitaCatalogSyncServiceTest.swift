import CoreDatabase
import CoreModel
import DataKavita
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppKavita

struct KavitaCatalogSyncServiceTest {
  @Test func fastSyncKeepsProgressWhenTheOldSeriesDisappears() async throws {
    let writer = RecordingKavitaRemoteCatalogWriter()
    let store = KavitaTestReaderSessionStore()
    func syncSeries(_ id: String) async throws -> KavitaCatalogSyncResult {
      let chapter = kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: id)
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")], series: [kavitaSeriesEntry(id: id, libraryId: "5")],
        entriesBySeriesId: [id: [chapter.copy { $0.progress = nil }]])
      return try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer, readerSessionStore: store
      ).fastSync(request: savedSessionRequest())
    }
    _ = try await syncSeries("12")
    let item = kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12").item
    store.saveProgress(item: item, locator: ReaderLocator(locatorType: .PAGE, page: 8))
    let result = try await syncSeries("13")
    #expect(result.catalogRemovedItemIds.isEmpty)
    #expect(writer.lastItems.first?.remoteFileType == "13")
    #expect(store.getProgress(item: item)?.page == 8)
  }

  @Test(arguments: [false, true], [false, true])
  func savedCatalogSurvivesUploadFailure(fast: Bool, journal: Bool) async throws {
    let writer = RecordingKavitaRemoteCatalogWriter()
    let store = KavitaTestReaderSessionStore()
    let chapter = kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")], series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
      entriesBySeriesId: ["12": [chapter]], uploadOffline: true)
    if !journal {
      store.saveProgress(item: chapter.item, locator: ReaderLocator(locatorType: .PAGE, page: 8),
                         syncState: .DIRTY, updatedAtEpochMillis: 1_800_000_000_000)
    }
    let backup = FakeKavitaApi(libraries: [], series: [], uploadOffline: true)
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { $0 == "https://backup.example" ? backup : api },
      remoteCatalogWriter: writer,
      readerSessionStore: store, journalRepository: journal
        ? KavitaRecordingJournalRepository(dirtyEntries: [journalEntry(chapter.item, rating: 7)]) : nil)
    let request = savedSessionRequest().copy { $0.backupBaseUrl = "https://backup.example" }
    defer {
      #expect(writer.writeCount == 1)
      #expect(api.libraryAccessTokens.count == 1)
      #expect(backup.libraryAccessTokens.isEmpty)
    }
    let result = try await fast ? service.fastSync(request: request) : service.sync(request: request)
    #expect(result.itemCount == 1)
    #expect(result.activeBaseUrl == request.baseUrl)
    #expect(backup.uploadAttempts == 1)
    #expect((try single(result.progressPushFailures) as? URLError)?.code == .timedOut)
    if !journal { #expect(store.getProgress(item: chapter.item)?.syncState == .DIRTY) }
  }

  @Test("sync reuses saved api key for kavita covers")
  func syncReusesSavedApiKeyForKavitaCovers() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(
          id: "12",
          libraryId: "5"
        )
      ]
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter()
    )

    try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        refreshToken: "saved-refresh-token",
        apiKey: "saved-api-key"
      )
    )

    #expect(api.seriesApiKeys == ["saved-api-key"])
  }

  @Test("sync emits determinate kavita progress updates")
  func syncEmitsDeterminateKavitaProgressUpdates() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(id: "12", libraryId: "5"), kavitaSeriesEntry(id: "13", libraryId: "5"),
        kavitaSeriesEntry(id: "14", libraryId: "5"),
      ]
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter()
    )
    var progressUpdates = [KavitaSyncProgress]()

    try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        apiKey: "saved-api-key"
      ),
      onProgress: { progressUpdates.append($0) }
    )

    #expect(
      distinctText(progressUpdates.map(\.message)) == [
        "Connecting", "Getting the book list", "Book details · 0 of 3 series",
        "Book details · 1 of 3 series", "Book details · 2 of 3 series",
        "Book details · 3 of 3 series", "Saving the library", "Reading history",
        "Uploading journal changes",
      ])
    #expect(progressUpdates.prefix(2).map(\.fraction) == [nil, nil])
    let fills = progressUpdates.compactMap(\.fraction)
    #expect(fills == fills.sorted())
    #expect((fills.last ?? 0) > 0.9)
  }

  @MainActor
  @Test("sync works off the caller's thread and reports each step on it")
  func syncWorksOffTheCallersThreadAndReportsEachStepOnIt() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(id: "12", libraryId: "5"), kavitaSeriesEntry(id: "13", libraryId: "5"),
      ])
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter())
    var messages: [String] = []
    try await service.sync(
      request: savedSessionRequest(),
      onProgress: { step in
        MainActor.assertIsolated()
        #expect(Thread.isMainThread)
        messages.append(step.message)
      })
    #expect(!api.seriesOnMain.isEmpty)
    #expect(!api.seriesOnMain.contains(true))
    #expect(messages.first == "Connecting")
    #expect(messages.last == "Uploading journal changes")
  }

  @Test("fast sync with nothing changed goes from checking straight to saving")
  func fastSyncWithNothingChangedGoesFromCheckingStraightToSaving() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series]
    )
    let writer = RecordingKavitaRemoteCatalogWriter()
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: writer
    )
    try await service.fastSync(request: savedSessionRequest())
    var progressUpdates = [KavitaSyncProgress]()

    try await service.fastSync(
      request: savedSessionRequest(),
      onProgress: { progressUpdates.append($0) }
    )

    let messages = distinctText(progressUpdates.map(\.message))
    #expect(
      Array(messages.prefix(3)) == ["Connecting", "Checking for changes", "Saving the library"])
    #expect(!messages.contains { literalPrefix($0, "Book details") })
  }

  @Test("sync fetches kavita series details serially")
  func syncFetchesKavitaSeriesDetailsSerially() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(id: "12", libraryId: "5"), kavitaSeriesEntry(id: "13", libraryId: "5"),
        kavitaSeriesEntry(id: "14", libraryId: "5"),
      ],
      detailDelayMillis: 10
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter()
    )

    try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        apiKey: "saved-api-key"
      )
    )

    #expect(api.maxConcurrentDetailRequests == 1)
  }

  @Test("sync skips unsupported kavita formats")
  func syncSkipsUnsupportedKavitaFormats() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(
          id: "12",
          libraryId: "5",
          format: FormatType.PDF
        )
      ]
    )
    let writer = RecordingKavitaRemoteCatalogWriter()
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: writer
    )

    let result = try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        apiKey: "saved-api-key"
      )
    )

    #expect(writer.lastItems.isEmpty)
    #expect(result.itemCount == 0)
  }

  @Test("sync reports kavita journal push failures")
  func syncReportsKavitaJournalPushFailures() async throws {
    let chapter = kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
      entriesBySeriesId: ["12": [chapter]]
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter(),
      journalRepository: KavitaRecordingJournalRepository(
        dirtyEntries: [journalEntry(chapter.item, rating: 8)]
      )
    )

    let result = try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        apiKey: "saved-api-key"
      )
    )

    #expect(result.progressPushFailures.count == 1)
    let checked = try single(result.progressPushFailures).localizedDescription
    #expect(checked == "Not needed in test.")
  }

  @Test("sync retries with refreshed api key after token refresh")
  func syncRetriesWithRefreshedApiKeyAfterTokenRefresh() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(
          id: "12",
          libraryId: "5"
        )
      ],
      unauthorizedSeriesRequests: 1,
      refreshedSession: KavitaSession(
        accessToken: "refreshed-access-token",
        refreshToken: "refreshed-refresh-token",
        apiKey: "refreshed-api-key"
      )
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter()
    )

    try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        refreshToken: "saved-refresh-token",
        apiKey: nil
      )
    )

    #expect(api.seriesApiKeys == [nil, "refreshed-api-key"])
  }

  @Test("sync refreshes saved token when journal pull is unauthorized")
  func syncRefreshesSavedTokenWhenJournalPullIsUnauthorized() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
      ],
      currentUserId: 1,
      unauthorizedJournalTokens: ["expired-access-token"],
      refreshedSession: KavitaSession(
        accessToken: "fresh-access-token",
        refreshToken: "fresh-refresh-token",
        apiKey: "fresh-api-key"
      )
    )
    let journalRepository = KavitaRecordingJournalRepository()
    // One book's journal is removed while the book list loads, another before the sign-in is renewed.
    journalRepository.itemIdAnswers.withLock { $0 = [["a", "b", "c"], ["b", "c", "new"], ["c", "new"]] }
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter(),
      journalRepository: journalRepository
    )

    let result = try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "expired-access-token",
        refreshToken: "saved-refresh-token",
        apiKey: "expired-api-key"
      )
    )

    #expect(api.currentUserAccessTokens == ["expired-access-token", "fresh-access-token"])
    #expect(api.refreshTokens == ["saved-refresh-token"])
    #expect(result.session?.accessToken == "fresh-access-token")
    #expect(journalRepository.replaceCount == 1)
    #expect(journalRepository.itemsOfPull.withLock { $0 } == ["a", "b", "c", "new"])
  }

  @Test("sync renews a turned-down request without starting over and reports the new pair at once")
  func syncRenewsATurnedDownRequestWithoutStartingOverAndReportsTheNewPairAtOnce() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(id: "12", libraryId: "5"), kavitaSeriesEntry(id: "13", libraryId: "5"),
      ],
      unauthorizedDetailTokens: ["saved-access-token"]
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter()
    )
    let renewedPairs = Mutex<[KavitaSession]>([])

    let result = try await service.sync(
      request: savedSessionRequest(),
      onSessionRenewed: { renewed in renewedPairs.withLock { $0.append(renewed) } }
    )

    #expect(api.libraryAccessTokens == ["saved-access-token"])
    #expect(api.detailRequests.sorted() == ["12", "13"])
    #expect(api.refreshTokens == ["saved-refresh-token"])
    #expect(renewedPairs.withLock { $0.map(\.accessToken) } == ["refreshed-access-token"])
    #expect(result.session?.accessToken == "refreshed-access-token")
  }

  @Test("sync that fails after a renewal has already reported the new pair")
  func syncThatFailsAfterARenewalHasAlreadyReportedTheNewPair() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(id: "12", libraryId: "5"), kavitaSeriesEntry(id: "13", libraryId: "5"),
      ],
      unauthorizedDetailTokens: ["saved-access-token"],
      detailFailuresBySeriesId: ["13": TestFailure("Server error")]
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter()
    )
    let renewedPairs = Mutex<[KavitaSession]>([])

    do {
      try await service.sync(
        request: savedSessionRequest(),
        onSessionRenewed: { renewed in renewedPairs.withLock { $0.append(renewed) } }
      )
      Issue.record("Expected the sync to fail.")
    } catch let exception as KavitaError {
      #expect(exception.message == "Server error")
    }

    #expect(renewedPairs.withLock { $0.map(\.accessToken) } == ["refreshed-access-token"])
  }

  @Test("sync renews a saved token past half its life before the first request")
  func syncRenewsASavedTokenPastHalfItsLifeBeforeTheFirstRequest() async throws {
    let nowSeconds = currentEpochMillis() / 1_000
    let agingToken = testJwt(
      issuedAtEpochSeconds: nowSeconds - 2 * 86_400, expiresAtEpochSeconds: nowSeconds + 86_400)
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: []
    )
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter()
    )
    let renewedPairs = Mutex<[KavitaSession]>([])

    try await service.fastSync(
      request: savedSessionRequest(accessToken: agingToken),
      onSessionRenewed: { renewed in renewedPairs.withLock { $0.append(renewed) } }
    )

    #expect(api.refreshTokens == ["saved-refresh-token"])
    #expect(api.libraryAccessTokens.first == "refreshed-access-token")
    #expect(renewedPairs.withLock { $0.map(\.accessToken) } == ["refreshed-access-token"])
  }

  @Test("sync maps Kavita zero rating to unrated journal entry")
  func syncMapsKavitaZeroRatingToUnratedJournalEntry() async throws {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
      ],
      currentUserId: 1,
      reviews: [
        KavitaUserReviewDto(
          id: 42,
          chapterId: 99,
          rating: 0,
          createdUtc: "2026-04-07T06:00:00Z"
        )
      ]
    )
    let journalRepository = KavitaRecordingJournalRepository()
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter(),
      journalRepository: journalRepository
    )

    try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        refreshToken: "saved-refresh-token",
        apiKey: "saved-api-key"
      )
    )

    let checked = try single(journalRepository.lastEntries).rating
    #expect(checked == nil)
  }

  @Test("sync refetches unchanged kavita series details")
  func syncRefetchesUnchangedKavitaSeriesDetails() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5", addedAtEpochMillis: 500)
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
      ]
    )
    let writer = RecordingKavitaRemoteCatalogWriter()
    let readerSessionStore = KavitaTestReaderSessionStore()
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: writer,
      readerSessionStore: readerSessionStore
    )
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )

    try await service.sync(request: request)
    try await service.sync(request: request)

    #expect(api.detailRequests == ["12", "12"])
    #expect(api.recentlyUpdatedRequests == 0)
    #expect(api.progressRequests.isEmpty)
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("99")])
    #expect(writer.syncGroups.count == 1)
    #expect(
      readerSessionStore.progressByItemIdFlow.value[SourceType.KAVITA.remoteItemId("99")]?.page == 3
    )
  }

  @Test("fast sync skips unchanged kavita series details after full sync")
  func fastSyncSkipsUnchangedKavitaSeriesDetailsAfterFullSync() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5", addedAtEpochMillis: 500)
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    let firstApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
      ]
    )
    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in firstApi },
      remoteCatalogWriter: writer
    ).sync(request: request)
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")]
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)

    #expect(firstApi.detailRequests == ["12"])
    #expect(secondApi.detailRequests.isEmpty)
    #expect(secondApi.recentlyUpdatedRequests == 1)
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("99")])
  }

  @Test("fast sync reads a series again when its genres or tags change on the server")
  func fastSyncReadsASeriesAgainWhenItsGenresOrTagsChangeOnTheServer() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5", addedAtEpochMillis: 500)
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = savedSessionRequest()
    let entries: ModelStringMap<[KavitaChapterCatalogEntry]> = [
      "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
    ]
    let firstApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      entriesBySeriesId: entries,
      metadataBySeriesId: ["12": KavitaSeriesMetadata(genres: ["Fantasy"])]
    )
    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in firstApi },
      remoteCatalogWriter: writer
    ).sync(request: request)
    let unchangedApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      entriesBySeriesId: entries,
      metadataBySeriesId: ["12": KavitaSeriesMetadata(genres: ["Fantasy"])]
    )
    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in unchangedApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)
    let editedApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      entriesBySeriesId: entries,
      metadataBySeriesId: ["12": KavitaSeriesMetadata(genres: ["Fantasy"], tags: ["Found Family"])]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in editedApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)

    let checked = try single(firstApi.detailSeries).genres
    #expect(checked == ["Fantasy"])
    #expect(unchangedApi.detailRequests.isEmpty)
    #expect(editedApi.detailRequests == ["12"])
    let editedTags = try single(editedApi.detailSeries).tags
    #expect(editedTags == ["Found Family"])
  }

  @Test("fast sync refetches changed kavita series and removes stale chapters")
  func fastSyncRefetchesChangedKavitaSeriesAndRemovesStaleChapters() async throws {
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    let firstApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [kavitaSeriesEntry(id: "12", libraryId: "5", lastChapterAddedAtEpochMillis: 100)],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
      ]
    )
    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in firstApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [kavitaSeriesEntry(id: "12", libraryId: "5", lastChapterAddedAtEpochMillis: 101)],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")]
      ]
    )

    let result = try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)

    #expect(secondApi.detailRequests == ["12"])
    #expect(result.itemCount == 1)
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("100")])
  }

  @Test("fast sync refetches recently updated kavita series")
  func fastSyncRefetchesRecentlyUpdatedKavitaSeries() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5", addedAtEpochMillis: 500)
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
    }
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      recentUpdates: [
        kavitaRecentUpdateEntry(
          seriesId: "12",
          libraryId: "5",
          chapterId: "100"
        )
      ],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")]
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)

    #expect(secondApi.detailRequests == ["12"])
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("100")])
  }

  @Test("fast sync does not repeatedly refetch stable kavita recent updates")
  func fastSyncDoesNotRepeatedlyRefetchStableKavitaRecentUpdates() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let recentUpdates = [
      kavitaRecentUpdateEntry(
        seriesId: "12",
        libraryId: "5",
        chapterId: "100"
      )
    ]
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).sync(request: request)
    }
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        recentUpdates: recentUpdates,
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
      #expect(api.detailRequests == ["12"])
    }
    let repeatedApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      recentUpdates: recentUpdates,
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "101", libraryId: "5", seriesId: "12")]
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in repeatedApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)

    #expect(repeatedApi.detailRequests.isEmpty)
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("100")])
  }

  @Test("fast sync only refetches summary changes when kavita recent feed is stable")
  func fastSyncOnlyRefetchesSummaryChangesWhenKavitaRecentFeedIsStable() async throws {
    let firstSeries = kavitaSeriesEntry(id: "12", libraryId: "5")
    let secondSeries = kavitaSeriesEntry(id: "13", libraryId: "5")
    let recentUpdates = [
      kavitaRecentUpdateEntry(seriesId: "12", libraryId: "5", chapterId: "100"),
      kavitaRecentUpdateEntry(seriesId: "13", libraryId: "5", chapterId: "200"),
    ]
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [firstSeries, secondSeries],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")],
          "13": [kavitaChapterEntry(chapterId: "199", libraryId: "5", seriesId: "13")],
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).sync(request: request)
    }
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [firstSeries, secondSeries],
        recentUpdates: recentUpdates,
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")],
          "13": [kavitaChapterEntry(chapterId: "200", libraryId: "5", seriesId: "13")],
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
      #expect(api.detailRequests.sorted() == ["12", "13"])
    }
    let changedApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [firstSeries.copy { $0.title = "Retitled Series" }, secondSeries],
      recentUpdates: recentUpdates,
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "101", libraryId: "5", seriesId: "12")],
        "13": [kavitaChapterEntry(chapterId: "201", libraryId: "5", seriesId: "13")],
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in changedApi },
      remoteCatalogWriter: writer
    ).fastSync(request: request)

    #expect(changedApi.detailRequests == ["12"])
    #expect(
      writer.lastItems.map(\.id) == [
        SourceType.KAVITA.remoteItemId("200"), SourceType.KAVITA.remoteItemId("101"),
      ])
  }

  @Test("fast sync removes missing kavita series")
  func fastSyncRemovesMissingKavitaSeries() async throws {
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
    }

    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: []
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
      #expect(api.detailRequests.isEmpty)
    }

    #expect(writer.lastItems.isEmpty)
    #expect(writer.syncGroups.isEmpty)
  }

  @Test("fast sync pulls kavita journal for unchanged entries")
  func fastSyncPullsKavitaJournalForUnchangedEntries() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key",
      pullJournalDuringFastSync: true
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
    }
    let journalRepository = KavitaRecordingJournalRepository()
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      currentUserId: 1,
      reviews: [
        KavitaUserReviewDto(
          id: 42,
          body: "Worth keeping",
          chapterId: 99,
          rating: 4,
          createdUtc: "2026-04-07T06:00:00Z"
        )
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer,
      journalRepository: journalRepository
    ).fastSync(request: request)

    #expect(secondApi.detailRequests.isEmpty)
    #expect(journalRepository.replaceCount == 1)
    #expect(journalRepository.lastEntries.map(\.itemId) == [SourceType.KAVITA.remoteItemId("99")])
  }

  @Test("fast sync skips kavita journal pull by default")
  func fastSyncSkipsKavitaJournalPullByDefault() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
    }
    let journalRepository = KavitaRecordingJournalRepository()
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      currentUserId: 1,
      reviews: [
        KavitaUserReviewDto(
          id: 42,
          body: "Worth keeping",
          chapterId: 99,
          rating: 4,
          createdUtc: "2026-04-07T06:00:00Z"
        )
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer,
      journalRepository: journalRepository
    ).fastSync(request: request)

    #expect(secondApi.detailRequests.isEmpty)
    #expect(secondApi.currentUserAccessTokens.isEmpty)
    #expect(journalRepository.replaceCount == 0)
  }

  @Test("fast sync pulls kavita progress for unchanged entries")
  func fastSyncPullsKavitaProgressForUnchangedEntries() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let writer = RecordingKavitaRemoteCatalogWriter()
    let readerSessionStore = KavitaTestReaderSessionStore()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key",
      pullUnchangedProgressDuringFastSync: true,
      pullJournalDuringFastSync: true
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer,
        readerSessionStore: readerSessionStore
      ).fastSync(request: request)
    }
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      progressByChapterId: [
        "99": KavitaProgressDto(
          chapterId: 99,
          pageNum: 10,
          lastModifiedUtc: "2026-04-08T06:00:00Z"
        )
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer,
      readerSessionStore: readerSessionStore
    ).fastSync(request: request)

    let item = try await single(writer.getItemsForSourceType(sourceType: .KAVITA))
    let progress = readerSessionStore.getProgress(item: item)
    #expect(secondApi.detailRequests.isEmpty)
    #expect(secondApi.progressRequests == ["99"])
    #expect(progress?.page == 10)
    #expect(progress?.syncState == SyncState.CLEAN)
  }

  @Test("fast sync refetches kavita series read since the last sync and pulls their progress")
  func fastSyncRefetchesKavitaSeriesReadSinceTheLastSyncAndPullsTheirProgress() async throws {
    let writer = RecordingKavitaRemoteCatalogWriter()
    let readerSessionStore = KavitaTestReaderSessionStore()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    let readChapter = kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")
    let unreadChapter = kavitaChapterEntry(chapterId: "120", libraryId: "5", seriesId: "13")
      .copy {
        $0.progress = nil
        $0.isExplicitUnreadReset = true
      }
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [
          kavitaSeriesEntry(
            id: "12", libraryId: "5", pagesRead: 3, latestReadDate: "2026-04-07T06:00:00"),
          kavitaSeriesEntry(
            id: "13", libraryId: "5", pagesRead: 0, latestReadDate: "0001-01-01T00:00:00"),
        ],
        entriesBySeriesId: ["12": [readChapter], "13": [unreadChapter]]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer,
        readerSessionStore: readerSessionStore
      ).sync(request: request)
    }

    let readElsewhere = readChapter.copy {
      $0.progress?.page = 10
      $0.progress?.updatedAtEpochMillis = 1_775_628_000_000
    }
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [
        kavitaSeriesEntry(
          id: "12", libraryId: "5", pagesRead: 10, latestReadDate: "2026-04-08T06:00:00"),
        kavitaSeriesEntry(
          id: "13", libraryId: "5", pagesRead: 0, latestReadDate: "2026-04-08T07:00:00"),
      ],
      entriesBySeriesId: ["12": [readElsewhere], "13": [unreadChapter]]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer,
      readerSessionStore: readerSessionStore
    ).fastSync(request: request)

    #expect(secondApi.detailRequests == ["12"])
    #expect(secondApi.progressRequests.isEmpty)
    let progress = readerSessionStore.getProgress(item: readElsewhere.item)
    #expect(progress?.page == 10)
    #expect(progress?.syncState == SyncState.CLEAN)
  }

  @Test("fast sync skips unchanged progress pull by default")
  func fastSyncSkipsUnchangedProgressPullByDefault() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let writer = RecordingKavitaRemoteCatalogWriter()
    let readerSessionStore = KavitaTestReaderSessionStore()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer,
        readerSessionStore: readerSessionStore
      ).fastSync(request: request)
    }
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      progressByChapterId: [
        "99": KavitaProgressDto(
          chapterId: 99,
          pageNum: 10,
          lastModifiedUtc: "2026-04-08T06:00:00Z"
        )
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer,
      readerSessionStore: readerSessionStore
    ).fastSync(request: request)

    #expect(secondApi.detailRequests.isEmpty)
    #expect(secondApi.progressRequests.isEmpty)
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("99")])
  }

  @Test("fast sync leaves catalog unchanged when unchanged progress pull fails")
  func fastSyncLeavesCatalogUnchangedWhenUnchangedProgressPullFails() async throws {
    let changedSeries = kavitaSeriesEntry(
      id: "12", libraryId: "5", lastChapterAddedAtEpochMillis: 100)
    let unchangedSeries = kavitaSeriesEntry(id: "13", libraryId: "5")
    let writer = RecordingKavitaRemoteCatalogWriter()
    let readerSessionStore = KavitaTestReaderSessionStore()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key",
      pullUnchangedProgressDuringFastSync: true
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [changedSeries, unchangedSeries],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")],
          "13": [kavitaChapterEntry(chapterId: "199", libraryId: "5", seriesId: "13")],
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer,
        readerSessionStore: readerSessionStore
      ).sync(request: request)
    }
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [changedSeries.copy { $0.lastChapterAddedAtEpochMillis = 101 }, unchangedSeries],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")]
      ],
      progressFailuresByChapterId: ["199": TestFailure("progress unavailable")]
    )

    do {
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
        remoteCatalogWriter: writer,
        readerSessionStore: readerSessionStore
      ).fastSync(request: request)
      Issue.record("Expected unchanged progress pull failure.")
    } catch let exception as KavitaError {
      #expect(exception.message == "progress unavailable")
    }

    #expect(secondApi.detailRequests == ["12"])
    #expect(secondApi.progressRequests == ["199"])
    #expect(
      writer.lastItems.map(\.id) == [
        SourceType.KAVITA.remoteItemId("99"), SourceType.KAVITA.remoteItemId("199"),
      ])
  }

  @Test("fast sync keeps progress journal events for unchanged entries")
  func fastSyncKeepsProgressJournalEventsForUnchangedEntries() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key",
      pullUnchangedProgressDuringFastSync: true,
      pullJournalDuringFastSync: true
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
    }
    let journalRepository = KavitaRecordingJournalRepository()
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      currentUserId: 1,
      progressByChapterId: [
        "99": KavitaProgressDto(
          chapterId: 99,
          pageNum: 24,
          lastModifiedUtc: "2026-04-08T06:00:00Z"
        )
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer,
      journalRepository: journalRepository
    ).fastSync(request: request)

    #expect(secondApi.detailRequests.isEmpty)
    #expect(secondApi.progressRequests == ["99"])
    #expect(journalRepository.lastEvents.map(\.itemId) == [SourceType.KAVITA.remoteItemId("99")])
  }

  @Test("fast sync fails when kavita recent update markers are unavailable")
  func fastSyncFailsWhenKavitaRecentUpdateMarkersAreUnavailable() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [series],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
    }

    do {
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in
          FakeKavitaApi(
            libraries: [kavitaLibrary("5")],
            series: [series],
            recentUpdatesFailure: KavitaError("recent markers unavailable"),
            entriesBySeriesId: [
              "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")]
            ]
          )
        },
        remoteCatalogWriter: writer
      ).fastSync(request: request)
      Issue.record("Expected recent update marker failure.")
    } catch {
      #expect(
        error.localizedDescription.range(of: "recent update markers", options: .literal) != nil)
    }

    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("99")])
  }

  @Test("sync does not require kavita recent update markers")
  func syncDoesNotRequireKavitaRecentUpdateMarkers() async throws {
    let series = kavitaSeriesEntry(id: "12", libraryId: "5")
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [series],
      recentUpdatesFailure: KavitaError("recent updates unavailable"),
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
      ]
    )
    let writer = RecordingKavitaRemoteCatalogWriter()
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: writer
    )

    try await service.sync(
      request: KavitaCatalogSyncRequest(
        displayName: "Kavita",
        baseUrl: "https://kavita.example",
        username: "reader",
        accessToken: "saved-access-token",
        apiKey: "saved-api-key"
      )
    )

    #expect(api.recentlyUpdatedRequests == 0)
    #expect(api.detailRequests == ["12"])
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("99")])
  }

  @Test("sync refetches changed kavita series")
  func syncRefetchesChangedKavitaSeries() async throws {
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    let firstApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [kavitaSeriesEntry(id: "12", libraryId: "5", lastChapterAddedAtEpochMillis: 100)],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
      ]
    )
    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in firstApi },
      remoteCatalogWriter: writer
    ).sync(request: request)
    let secondApi = FakeKavitaApi(
      libraries: [kavitaLibrary("5")],
      series: [kavitaSeriesEntry(id: "12", libraryId: "5", lastChapterAddedAtEpochMillis: 101)],
      entriesBySeriesId: [
        "12": [kavitaChapterEntry(chapterId: "100", libraryId: "5", seriesId: "12")]
      ]
    )

    try await KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in secondApi },
      remoteCatalogWriter: writer
    ).sync(request: request)

    #expect(secondApi.detailRequests == ["12"])
    #expect(writer.lastItems.map(\.id) == [SourceType.KAVITA.remoteItemId("100")])
  }

  @Test("sync removes missing kavita series")
  func syncRemovesMissingKavitaSeries() async throws {
    let writer = RecordingKavitaRemoteCatalogWriter()
    let request = KavitaCatalogSyncRequest(
      displayName: "Kavita",
      baseUrl: "https://kavita.example",
      username: "reader",
      accessToken: "saved-access-token",
      apiKey: "saved-api-key"
    )
    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
        entriesBySeriesId: [
          "12": [kavitaChapterEntry(chapterId: "99", libraryId: "5", seriesId: "12")]
        ]
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).sync(request: request)
    }

    do {
      let api = FakeKavitaApi(
        libraries: [kavitaLibrary("5")],
        series: []
      )
      try await KavitaCatalogSyncService(
        kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
        remoteCatalogWriter: writer
      ).sync(request: request)
    }

    #expect(writer.lastItems.isEmpty)
  }
}

func single<T>(_ values: [T]) throws -> T {
  try #require(values.count == 1)
  return try #require(values.first)
}

private func kavitaLibrary(_ remoteId: String, title: String = "Comics") -> Library {
  Library(
    id: SourceType.KAVITA.remoteLibraryId(remoteId), sourceType: .KAVITA, title: title,
    remoteId: remoteId)
}

private func kavitaSeriesEntry(
  id: String, libraryId: String, title: String? = nil, format: FormatType = .CBZ,
  addedAtEpochMillis: Int64? = nil, lastChapterAddedAtEpochMillis: Int64 = 100,
  pagesRead: Int? = nil, latestReadDate: String? = nil
) -> KavitaSeriesEntry {
  KavitaSeriesEntry(
    id: id, libraryId: libraryId, title: title ?? "Series \(id)", format: format,
    pages: 24, addedAtEpochMillis: addedAtEpochMillis,
    lastChapterAddedAtEpochMillis: lastChapterAddedAtEpochMillis,
    coverUrl: "https://kavita.example/api/Image/series-cover?seriesId=\(id)&apiKey=seed",
    pagesRead: pagesRead, latestReadDate: latestReadDate)
}

private func kavitaRecentUpdateEntry(
  seriesId: String, libraryId: String? = nil, createdAtEpochMillis: Int64? = nil,
  chapterId: String? = nil, volumeId: String? = nil, count: Int? = 1
) -> KavitaSeriesUpdateEntry {
  KavitaSeriesUpdateEntry(
    seriesId: seriesId, libraryId: libraryId, createdAtEpochMillis: createdAtEpochMillis,
    chapterId: chapterId, volumeId: volumeId, count: count)
}

private func kavitaChapterEntry(chapterId: String, libraryId: String, seriesId: String)
  -> KavitaChapterCatalogEntry
{
  let id = SourceType.KAVITA.remoteItemId(chapterId)
  return KavitaChapterCatalogEntry(
    item: ReadableItem(
      id: id, sourceType: .KAVITA, libraryId: SourceType.KAVITA.remoteLibraryId(libraryId),
      remoteId: chapterId, remoteFileType: seriesId, title: "Chapter \(chapterId)", format: .CBZ,
      pageCount: 24),
    progress: ReadingProgress(
      itemId: id, locatorType: .PAGE, page: 3, percent: 0.125,
      isFinished: false, updatedAtEpochMillis: 1_775_541_600_000),
    isExplicitUnreadReset: false)
}

private final class RecordingKavitaRemoteCatalogWriter: RemoteCatalogWriter {
  private let writes = Mutex(0)
  var writeCount: Int { writes.withLock { $0 } }
  private let state = Mutex((items: [ReadableItemEntity](), groups: [RemoteCatalogSyncGroup]()))
  var lastItems: [ReadableItemEntity] { state.withLock { $0.items } }
  var syncGroups: [RemoteCatalogSyncGroup] { state.withLock { $0.groups } }

  func getItemsForSourceType(sourceType: SourceType) async throws -> [ReadableItem] {
    try lastItems.filter { textEquals($0.sourceType, sourceType.rawValue) }.map {
      try #require($0.toDomainOrNull())
    }
  }
  func getCatalogSyncGroups(sourceType: SourceType) async throws -> [RemoteCatalogSyncGroup] {
    syncGroups
  }
  private func group(_ value: RemoteCatalogSyncGroupEntity) -> RemoteCatalogSyncGroup {
    RemoteCatalogSyncGroup(
      groupId: value.groupId, libraryId: value.libraryId, fingerprint: value.fingerprint)
  }
  func replaceSourceCatalog(
    sourceType: SourceType, libraries: [LibraryEntity], items: [ReadableItemEntity],
    syncGroups: [RemoteCatalogSyncGroupEntity]
  ) async throws {
    writes.withLock { $0 += 1 }
    state.withLock { $0 = (items, syncGroups.map(group)) }
  }
  func applySourceCatalogDelta(delta: RemoteCatalogDelta) async throws {
    writes.withLock { $0 += 1 }
    state.withLock { state in
      var items = ModelStringMap<ReadableItemEntity>()
      for item in state.items {
        if textEquals(item.sourceType, delta.sourceType.rawValue)
          && delta.removeItemIds.contains(item.id)
        {
          continue
        }
        items[item.id] = item
      }
      for item in delta.upsertItems { items[item.id] = item }
      state.items = items.values
      state.groups.removeAll { old in
        delta.removeSyncGroupIds.contains(old.groupId)
          || delta.syncGroups.contains { textEquals($0.groupId, old.groupId) }
      }
      state.groups += delta.syncGroups.map(group)
    }
  }
}

final class KavitaTestReaderSessionStore: ReaderSessionStore {
  let isHydratedFlow = CurrentValueFlow(true)
  let progressByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderProgressSnapshot>())
  let sessionByItemIdFlow = CurrentValueFlow(ModelStringMap<ReaderSessionSnapshot>())
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot? {
    progressByItemIdFlow.value[item.id]
  }
  func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) {
    progressByItemIdFlow.update {
      $0[item.id] = ReaderProgressSnapshot(
        itemId: item.id, locatorType: locator.locatorType,
        page: locator.page, cfi: locator.cfi, percent: locator.percent, isFinished: isFinished,
        isExplicitUnreadReset: isExplicitUnreadReset, syncState: syncState,
        updatedAtEpochMillis: updatedAtEpochMillis)
    }
  }
  func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool {
    var replaced = false
    progressByItemIdFlow.update {
      guard $0[expected.itemId] == expected else { return }
      $0[expected.itemId] = replacement
      replaced = true
    }
    return replaced
  }
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot? {
    sessionByItemIdFlow.value[item.id]
  }
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>) {
    sessionByItemIdFlow.update {
      $0[itemId] = ReaderSessionSnapshot(
        itemId: itemId, pageCount: pageCount, preferences: preferences)
    }
  }
  func clearProgress(itemId: String) { progressByItemIdFlow.update { $0[itemId] = nil } }
  func clearItem(itemId: String) {
    clearProgress(itemId: itemId)
    sessionByItemIdFlow.update { $0[itemId] = nil }
  }
  func restoreItem(itemId: String) {}
}

final class KavitaRecordingJournalRepository: JournalRepository {
  private let dirtyEntries: [ItemJournalEntry]
  private let snapshot = CurrentValueFlow(JournalSnapshot())
  private let cache = Mutex(
    (
      count: 0, events: [JournalReadingEvent](), entries: [ItemJournalEntry](),
      sessions: [JournalReadingSession]()
    ))
  /// What the journal holds each time it is asked. The last answer stays.
  let itemIdAnswers = Mutex<[ModelStringSet]>([])
  let itemsOfPull = Mutex<ModelStringSet?>(nil)
  func getJournalItemIdsForSource(sourceType: SourceType) async throws -> ModelStringSet {
    itemIdAnswers.withLock { $0.count > 1 ? $0.removeFirst() : $0.first ?? [] }
  }
  var replaceCount: Int { cache.withLock { $0.count } }
  var lastEvents: [JournalReadingEvent] { cache.withLock { $0.events } }
  var lastEntries: [ItemJournalEntry] { cache.withLock { $0.entries } }
  var lastSessions: [JournalReadingSession] { cache.withLock { $0.sessions } }
  init(dirtyEntries: [ItemJournalEntry] = []) { self.dirtyEntries = dirtyEntries }
  func observeSnapshot() -> ModelFlow<JournalSnapshot> { snapshot.flow }
  func recordReaderProgress(input: JournalProgressInput) async throws {}
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {}
  func deleteItemJournal(itemId: String) async throws {}
  func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
    dirtyEntries.filter { $0.sourceType == sourceType }
  }
  func replaceCleanSourceJournalCache(
    sourceType: SourceType, events: [JournalReadingEvent], entries: [ItemJournalEntry],
    sessions: [JournalReadingSession], preserveReviewFieldsWhenIncomingBlank: Bool,
    preserveRatingWhenIncomingBlank: Bool, preserveReadingEventsWhenIncomingIncomplete: Bool,
    preserveReadingSessionsWhenIncomingIncomplete: Bool,
    readingEventReplacementItemIds: ModelStringSet?,
    readingSessionReplacementItemIds: ModelStringSet?,
    journalEntryReplacementItemIds: ModelStringSet?,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet?
  ) async throws {
    itemsOfPull.withLock { $0 = JournalPull.current?.items }
    cache.withLock { $0 = ($0.count + 1, events, entries, sessions) }
  }
}

func journalEntry(_ item: ReadableItem, rating: Int? = nil, reviewText: String = "")
  -> ItemJournalEntry
{
  ItemJournalEntry(
    itemId: item.id, sourceType: item.sourceType, libraryId: item.libraryId,
    itemTitle: item.title, coverUrl: item.coverUrl, itemKind: item.kind, format: item.format,
    rating: rating, reviewText: reviewText, reviewedAtEpochMillis: nil, updatedAtEpochMillis: 1000,
    syncState: .DIRTY)
}

private func savedSessionRequest(accessToken: String = "saved-access-token")
  -> KavitaCatalogSyncRequest
{
  KavitaCatalogSyncRequest(
    displayName: "Kavita", baseUrl: "https://kavita.example",
    username: "reader", accessToken: accessToken, refreshToken: "saved-refresh-token",
    apiKey: "saved-api-key")
}

func testJwt(issuedAtEpochSeconds: Int64, expiresAtEpochSeconds: Int64) -> String {
  [
    #"{"alg":"HS512","typ":"JWT"}"#,
    #"{"name":"reader","iat":\#(issuedAtEpochSeconds),"exp":\#(expiresAtEpochSeconds)}"#,
  ]
  .map {
    Data($0.utf8).base64EncodedString()
      .replacingOccurrences(of: "+", with: "-", options: .literal)
      .replacingOccurrences(of: "/", with: "_", options: .literal)
      .replacingOccurrences(of: "=", with: "", options: .literal)
  }
  .joined(separator: ".") + ".signature"
}

private struct TestFailure: Hashable, Sendable {
  let message: String
  init(_ message: String) { self.message = message }
}

private final class FakeKavitaApi: StubKavitaApi {
  private let uploadOffline: Bool
  private let attempts = Mutex(0)
  var uploadAttempts: Int { attempts.withLock { $0 } }
  private func checkUpload() throws {
    attempts.withLock { $0 += 1 }
    if uploadOffline { throw URLError(.timedOut) }
  }
  enum Request { case renewal, metadata, journalPull, journalPush }
  private let cancelledRequest: Request?
  private let libraries: [Library]
  private let series: [KavitaSeriesEntry]
  private let recentUpdatesFailure: (any Error)?
  private let recentUpdates: [KavitaSeriesUpdateEntry]
  private let entriesBySeriesId: ModelStringMap<[KavitaChapterCatalogEntry]>
  private let progressByChapterId: ModelStringMap<KavitaProgressDto>
  private let progressFailuresByChapterId: ModelStringMap<TestFailure>
  private let unauthorizedSeriesRequests: Int
  private let unauthorizedJournalTokens: ModelStringSet
  private let currentUserId: Int?
  private let reviews: [KavitaUserReviewDto]
  private let detailDelayMillis: Int64
  private let unauthorizedDetailTokens: ModelStringSet
  private let detailFailuresBySeriesId: ModelStringMap<TestFailure>
  private let metadataBySeriesId: ModelStringMap<KavitaSeriesMetadata>
  private let refreshedSession: KavitaSession
  private struct Calls {
    var seriesApiKeys: [String?] = []
    var seriesOnMain: [Bool] = []
    var detailRequests: [String] = []
    var detailSeries: [KavitaSeriesEntry] = []
    var progressRequests: [String] = []
    var currentUserAccessTokens: [String] = []
    var libraryAccessTokens: [String] = []
    var refreshTokens: [String] = []
    var maxConcurrentDetailRequests: Int = 0
    var recentlyUpdatedRequests: Int = 0
    var inFlight = 0
  }
  private let calls = Mutex(Calls())
  var seriesApiKeys: [String?] { calls.withLock { $0.seriesApiKeys } }
  var seriesOnMain: [Bool] { calls.withLock { $0.seriesOnMain } }
  var detailRequests: [String] { calls.withLock { $0.detailRequests } }
  var detailSeries: [KavitaSeriesEntry] { calls.withLock { $0.detailSeries } }
  var progressRequests: [String] { calls.withLock { $0.progressRequests } }
  var currentUserAccessTokens: [String] { calls.withLock { $0.currentUserAccessTokens } }
  var libraryAccessTokens: [String] { calls.withLock { $0.libraryAccessTokens } }
  var refreshTokens: [String] { calls.withLock { $0.refreshTokens } }
  var maxConcurrentDetailRequests: Int { calls.withLock { $0.maxConcurrentDetailRequests } }
  var recentlyUpdatedRequests: Int { calls.withLock { $0.recentlyUpdatedRequests } }

  init(
    libraries: [Library],
    series: [KavitaSeriesEntry],
    recentUpdatesFailure: (any Error)? = nil,
    recentUpdates: [KavitaSeriesUpdateEntry] = [],
    entriesBySeriesId: ModelStringMap<[KavitaChapterCatalogEntry]> = [:],
    currentUserId: Int? = nil,
    progressByChapterId: ModelStringMap<KavitaProgressDto> = [:],
    progressFailuresByChapterId: ModelStringMap<TestFailure> = [:],
    unauthorizedSeriesRequests: Int = 0,
    unauthorizedJournalTokens: ModelStringSet = [],
    reviews: [KavitaUserReviewDto] = [],
    detailDelayMillis: Int64 = 0,
    unauthorizedDetailTokens: ModelStringSet = [],
    detailFailuresBySeriesId: ModelStringMap<TestFailure> = [:],
    metadataBySeriesId: ModelStringMap<KavitaSeriesMetadata> = [:],
    refreshedSession: KavitaSession = KavitaSession(
      accessToken: "refreshed-access-token", refreshToken: "refreshed-refresh-token",
      apiKey: "refreshed-api-key"),
    cancelledRequest: Request? = nil, uploadOffline: Bool = false
  ) {
    self.uploadOffline = uploadOffline
    self.cancelledRequest = cancelledRequest
    self.libraries = libraries
    self.series = series
    self.recentUpdatesFailure = recentUpdatesFailure
    self.recentUpdates = recentUpdates
    self.entriesBySeriesId = entriesBySeriesId
    self.progressByChapterId = progressByChapterId
    self.progressFailuresByChapterId = progressFailuresByChapterId
    self.unauthorizedSeriesRequests = unauthorizedSeriesRequests
    self.unauthorizedJournalTokens = unauthorizedJournalTokens
    self.currentUserId = currentUserId
    self.reviews = reviews
    self.detailDelayMillis = detailDelayMillis
    self.unauthorizedDetailTokens = unauthorizedDetailTokens
    self.detailFailuresBySeriesId = detailFailuresBySeriesId
    self.metadataBySeriesId = metadataBySeriesId
    self.refreshedSession = refreshedSession
  }

  func login(username: String, password: String) async throws -> KavitaSession {
    KavitaSession(accessToken: "access-token", refreshToken: "refresh-token", apiKey: "api-key")
  }
  func refreshSession(refreshToken: String, accessToken: String?, apiKey: String?) async throws
    -> KavitaSession
  {
    calls.withLock { $0.refreshTokens.append(refreshToken) }
    if cancelledRequest == .renewal { throw URLError(.cancelled) }
    return refreshedSession
  }
  func getLibraries(accessToken: String) async throws -> [Library] {
    calls.withLock { $0.libraryAccessTokens.append(accessToken) }
    return libraries
  }
  func getSeries(accessToken: String, apiKey: String?) async throws -> [KavitaSeriesEntry] {
    try calls.withLock {
      $0.seriesOnMain.append(Thread.isMainThread)
      $0.seriesApiKeys.append(apiKey)
      if $0.seriesApiKeys.count <= unauthorizedSeriesRequests {
        throw KavitaUnauthorizedException()
      }
    }
    return series
  }
  func getRecentlyUpdatedSeries(accessToken: String) async throws -> [KavitaSeriesUpdateEntry] {
    calls.withLock { $0.recentlyUpdatedRequests += 1 }
    if let recentUpdatesFailure { throw recentUpdatesFailure }
    return recentUpdates
  }
  func getSeriesDetail(accessToken: String, series: KavitaSeriesEntry) async throws
    -> [KavitaChapterCatalogEntry]
  {
    calls.withLock {
      $0.inFlight += 1
      $0.maxConcurrentDetailRequests = max($0.inFlight, $0.maxConcurrentDetailRequests)
    }
    defer { calls.withLock { $0.inFlight -= 1 } }
    if detailDelayMillis > 0 { try await Task.sleep(for: .milliseconds(detailDelayMillis)) }
    if unauthorizedDetailTokens.contains(accessToken) { throw KavitaUnauthorizedException() }
    if let failure = detailFailuresBySeriesId[series.id] { throw KavitaError(failure.message) }
    calls.withLock {
      $0.detailRequests.append(series.id)
      $0.detailSeries.append(series)
    }
    return entriesBySeriesId[series.id] ?? []
  }
  func getSeriesMetadata(accessToken: String, seriesId: String) async throws
    -> KavitaSeriesMetadata?
  {
    if cancelledRequest == .metadata { throw URLError(.cancelled) }
    return metadataBySeriesId[seriesId]
  }
  func getProgress(accessToken: String, chapterId: String) async throws -> KavitaProgressDto {
    calls.withLock { $0.progressRequests.append(chapterId) }
    try checkUpload()
    if let failure = progressFailuresByChapterId[chapterId] { throw KavitaError(failure.message) }
    return progressByChapterId[chapterId]
      ?? KavitaProgressDto(
        chapterId: kotlinIntOrNull(chapterId), pageNum: 3, lastModifiedUtc: "2026-04-07T06:00:00Z")
  }
  func getCurrentUserId(accessToken: String) async throws -> Int? {
    calls.withLock { $0.currentUserAccessTokens.append(accessToken) }
    if cancelledRequest == .journalPull { throw URLError(.cancelled) }
    if unauthorizedJournalTokens.contains(accessToken) { throw KavitaUnauthorizedException() }
    return currentUserId
  }
  func getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Bool) async throws
    -> KavitaChapterInfoDto
  {
    if cancelledRequest == .journalPush { throw URLError(.cancelled) }
    try checkUpload()
    throw KavitaError("Not needed in test.")
  }
  func getAllReviews(accessToken: String, userId: Int?) async throws -> [KavitaUserReviewDto] {
    reviews
  }
  func getReadingHistory(accessToken: String, libraryId: Int) async throws
    -> [KavitaReadingHistoryItemDto]
  { [] }
  func downloadPageImage(accessToken: String, chapterId: String, pageIndex: Int, apiKey: String?)
    async throws -> Data
  { Data() }
  func downloadPageThumbnail(
    accessToken: String, chapterId: String, pageNumber: Int, apiKey: String?
  ) async throws -> Data { Data() }
  func downloadCover(accessToken: String, coverUrl: String, apiKey: String?) async throws -> Data {
    Data()
  }
  func downloadChapter(accessToken: String, chapterId: String, apiKey: String?, destination: URL)
    async throws
  {
    try Data().write(to: destination)
  }
}

extension KavitaCatalogSyncServiceTest {
  @MainActor
  @Test func addedFastSyncDrainsProgressOnCallerBeforeThrowing() async throws {
    let api = FakeKavitaApi(libraries: [], series: [], recentUpdatesFailure: KavitaError("failed"))
    let service: any KavitaCatalogSyncer = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter())
    var steps: [KavitaSyncProgress] = []
    do {
      try await service.fastSync(
        request: savedSessionRequest(),
        onProgress: {
          MainActor.assertIsolated()
          steps.append($0)
        })
      Issue.record("Expected a marker failure")
    } catch {
      #expect(
        error.localizedDescription
          == "Kavita fast sync needs recent update markers. Run Sync Kavita for a full resync, then try Fast Sync again."
      )
      #expect(steps == [KavitaSyncSteps.connecting, KavitaSyncSteps.checkingChanges])
    }
  }

  @Test func addedFastSyncRetriesWrappedMarkerTransportFailureOnBackup() async throws {
    let first = FakeKavitaApi(
      libraries: [], series: [], recentUpdatesFailure: URLError(.cannotConnectToHost))
    let backup = FakeKavitaApi(libraries: [], series: [])
    let request = savedSessionRequest().copy { $0.backupBaseUrl = "https://backup.example" }
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory {
        textEquals($0, request.baseUrl) ? first : backup
      },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter())
    let result = try await service.fastSync(request: request)
    #expect(first.recentlyUpdatedRequests == 1)
    #expect(backup.recentlyUpdatedRequests == 1)
    #expect(result.activeBaseUrl == request.backupBaseUrl)
  }

  @Test func addedConnectUsesPasswordOrRejectsMissingCredentials() async throws {
    let api = FakeKavitaApi(libraries: [kavitaLibrary("5")], series: [])
    let service: any KavitaCatalogSyncer = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: RecordingKavitaRemoteCatalogWriter())
    let request = savedSessionRequest().copy { $0.password = "password" }
    let connected = try await service.connect(request: request)
    #expect(connected.libraryCount == 1)
    #expect(connected.libraries == [kavitaLibrary("5")])
    #expect(
      connected.session
        == KavitaSession(
          accessToken: "access-token", refreshToken: "refresh-token", apiKey: "api-key"))
    #expect(connected.activeBaseUrl == request.baseUrl)
    let invalid = request.copy {
      $0.password = "  "
      $0.accessToken = nil
    }
    do {
      _ = try await service.connect(request: invalid)
      Issue.record("Expected a missing sign-in failure")
    } catch {
      #expect(error.localizedDescription == "Kavita needs a password or a saved sign-in.")
    }
    #expect(api.libraryAccessTokens == ["access-token"])
  }
}

extension KavitaCatalogSyncServiceTest {
  @Test(arguments: [false, true])
  func fixRound1CancelledMetadataStopsBeforeCatalogWrite(fast: Bool) async {
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")], series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
      cancelledRequest: .metadata)
    let writer = RecordingKavitaRemoteCatalogWriter()
    await expectCancelledSync(api, writer: writer, fast: fast)
    #expect(api.detailRequests.isEmpty)
    #expect(writer.writeCount == 0)
  }

  @Test(arguments: [false, true])
  func fixRound1CancelledEarlyRenewalStopsBeforeLibraries(fast: Bool) async {
    let now = currentEpochMillis() / 1000
    let token = testJwt(issuedAtEpochSeconds: now - 2 * 86_400, expiresAtEpochSeconds: now + 86_400)
    let api = FakeKavitaApi(libraries: [], series: [], cancelledRequest: .renewal)
    let writer = RecordingKavitaRemoteCatalogWriter()
    await expectCancelledSync(api, writer: writer, fast: fast, request: savedSessionRequest(accessToken: token))
    #expect(api.refreshTokens == ["saved-refresh-token"])
    #expect(api.libraryAccessTokens.isEmpty)
    #expect(writer.writeCount == 0)
  }

  @Test func fixRound1CancelledRecentUpdatesPropagateWithoutMarkerError() async {
    let api = FakeKavitaApi(libraries: [], series: [], recentUpdatesFailure: URLError(.cancelled))
    let writer = RecordingKavitaRemoteCatalogWriter()
    await expectCancelledSync(api, writer: writer, fast: true)
    #expect(api.recentlyUpdatedRequests == 1)
    #expect(writer.writeCount == 0)
  }

  @Test(arguments: [false, true])
  func fixRound1CancelledJournalPullStopsBeforeUpload(fast: Bool) async {
    let api = FakeKavitaApi(libraries: [kavitaLibrary("5")], series: [], cancelledRequest: .journalPull)
    let writer = RecordingKavitaRemoteCatalogWriter()
    let journal = KavitaRecordingJournalRepository()
    let request = savedSessionRequest().copy { $0.pullJournalDuringFastSync = true }
    let steps = await expectCancelledSync(api, writer: writer, fast: fast, request: request, journal: journal)
    #expect(writer.writeCount == 1)
    #expect(api.currentUserAccessTokens == ["saved-access-token"])
    #expect(journal.replaceCount == 0)
    #expect(steps.last == KavitaSyncSteps.readingHistory)
    #expect(!steps.contains(KavitaSyncSteps.uploadingJournal))
  }

  @Test func fixRound1CancelledJournalPushPropagatesCancellation() async {
    let chapter = kavitaChapterEntry(chapterId: "42", libraryId: "5", seriesId: "12")
    let api = FakeKavitaApi(
      libraries: [kavitaLibrary("5")], series: [kavitaSeriesEntry(id: "12", libraryId: "5")],
      entriesBySeriesId: ["12": [chapter]], cancelledRequest: .journalPush)
    let journal = KavitaRecordingJournalRepository(dirtyEntries: [journalEntry(chapter.item, rating: 8)])
    let steps = await expectCancelledSync(
      api, writer: RecordingKavitaRemoteCatalogWriter(), fast: true, journal: journal)
    #expect(steps.last == KavitaSyncSteps.uploadingJournal)
  }

  @discardableResult
  private func expectCancelledSync(
    _ api: FakeKavitaApi, writer: RecordingKavitaRemoteCatalogWriter, fast: Bool,
    request: KavitaCatalogSyncRequest = savedSessionRequest(),
    journal: KavitaRecordingJournalRepository? = nil
  ) async -> [KavitaSyncProgress] {
    let service = KavitaCatalogSyncService(
      kavitaApiFactory: ClosureKavitaApiFactory { _ in api },
      remoteCatalogWriter: writer, journalRepository: journal)
    var steps: [KavitaSyncProgress] = []
    await #expect(throws: CancellationError.self) {
      if fast {
        try await service.fastSync(request: request, onProgress: { steps.append($0) })
      } else {
        try await service.sync(request: request, onProgress: { steps.append($0) })
      }
    }
    #expect(!Task.isCancelled)
    return steps
  }
}
