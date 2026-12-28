import CoreModel
import Foundation
import Testing

@testable import DataKavita

struct KavitaJournalSyncSupportTest {
  @Test func replacementUsesSnapshotFromBeforeReviewRequest() async throws {
    let item = readableItem(sourceType: .KAVITA, remoteId: "42")
    let old = journalEntry(item: item, rating: 7, reviewText: "old").copy { $0.syncState = .CLEAN }
    let repository = RecordingJournalRepository()
    let api = FakeKavitaApi(currentUserId: 1)
    repository.readClean = { api.requestedReviewUserId == nil ? [old] : [] }
    try await pullKavitaJournalCache(
      api: api, accessToken: "test", libraries: [], entries: [], journalRepository: repository)
    #expect(api.requestedReviewUserId == 1)
    #expect(repository.pullAtReplacement?.source == .KAVITA)
    #expect(repository.pullAtReplacement?.clean[item.id] == old)
  }

  @Test func cancellationAfterAcceptanceDoesNotResendReview() async throws {
    let item = readableItem(sourceType: .KAVITA, remoteId: "42")
    let repository = PendingReview(journalEntry(item: item, rating: 7, reviewText: "Review"))
    let first = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))
    first.cancelAfterReview = true
    let sync = Task {
      try await pushDirtyKavitaJournalEntries(
        api: first, accessToken: "sync", entries: [item], journalRepository: repository,
        itemsAreWholeCatalog: true)
    }
    await #expect(throws: CancellationError.self) { try await sync.value }
    let second = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))
    try await pushDirtyKavitaJournalEntries(
      api: second, accessToken: "background", entries: [item], journalRepository: repository,
      itemsAreWholeCatalog: false)
    #expect(first.updatedReviewBody == "Review")
    #expect(second.calls.isEmpty)
  }

  @Test func concurrentUploadsSendReviewOnce() async throws {
    let item = readableItem(sourceType: .KAVITA, remoteId: "42")
    let repository = PendingReview(journalEntry(item: item, rating: 7, reviewText: "Review"))
    let first = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))
    let second = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))
    async let sync = pushDirtyKavitaJournalEntries(
      api: first, accessToken: "sync", entries: [item], journalRepository: repository,
      itemsAreWholeCatalog: true)
    async let background = pushDirtyKavitaJournalEntries(
      api: second, accessToken: "background", entries: [item], journalRepository: repository,
      itemsAreWholeCatalog: false)
    let failures = try await (sync, background)
    #expect(failures.0.isEmpty && failures.1.isEmpty)
    #expect([first.updatedReviewBody, second.updatedReviewBody].compactMap { $0 } == ["Review"])
  }

  private actor PendingReview: JournalRepository {
    var pending: ItemJournalEntry?
    init(_ entry: ItemJournalEntry) { pending = entry }
    nonisolated func observeSnapshot() -> ModelFlow<JournalSnapshot> {
      CurrentValueFlow(JournalSnapshot()).flow
    }
    func recordReaderProgress(input: JournalProgressInput) async throws {}
    func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
    func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {}
    func deleteItemJournal(itemId: String) async throws {}
    func getDirtyJournalEntriesForSource(sourceType: SourceType) async throws -> [ItemJournalEntry] {
      [pending].compactMap { $0 }
    }
    func markJournalEntrySyncState(itemId: String, syncState: SyncState) async throws {
      for _ in 0..<50 { await Task.yield() }
      try Task.checkCancellation()
      if syncState == .CLEAN { pending = nil }
    }
  }

  @Test(
    "kavita pull maps user scoped reviews and per-library reading history into clean journal cache")
  func test01() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository()
    let api = FakeKavitaApi(
      currentUserId: 1,
      reviews: [
        KavitaUserReviewDto(
          id: 9, body: "Strong chapter", chapterId: 42, rating: 3.5,
          createdUtc: "2026-04-20T12:00:00Z")
      ],
      historyByLibrary: [
        4: [
          KavitaReadingHistoryItemDto(
            sessionId: 123, startTimeUtc: "2026-04-21T10:00:00.1234567",
            endTimeUtc: "2026-04-21T10:30:00.1234567",
            chapters: [
              KavitaReadingHistoryChapterItemDto(
                chapterId: 42, startTimeUtc: "2026-04-21T10:00:00.1234567",
                endTimeUtc: "2026-04-21T10:30:00.1234567", startPage: 1, endPage: 10,
                totalPages: 20, completed: true)
            ])
        ]
      ],
    )

    try await pullKavitaJournalCache(
      api: api,
      accessToken: "token",
      libraries: [
        Library(
          id: "kavita:library:4", sourceType: SourceType.KAVITA, title: "Library", remoteId: "4",
          contentType: LibraryContentType.COMICS)
      ],
      entries: [KavitaChapterCatalogEntry(item: item, progress: nil)],
      journalRepository: repository,
    )

    assertEquals(SourceType.KAVITA, repository.replacedSourceType)
    assertEquals([4], api.requestedHistoryLibraries)
    assertEquals(1, api.requestedReviewUserId)
    assertEquals(7, repository.replacedEntries.single().rating)
    assertEquals("Strong chapter", repository.replacedEntries.single().reviewText)
    assertEquals("9", repository.replacedEntries.single().remoteEntryId)
    assertEquals(SyncState.CLEAN, repository.replacedEntries.single().syncState)
    assertEquals(JournalReadingEventType.FINISHED, repository.replacedEvents.single().eventType)
    assertEquals(0.5, repository.replacedEvents.single().toPercent ?? -1.0, 0.0001)
    assertEquals("123", repository.replacedEvents.single().remoteEventId)
    assertEquals(30 * 60 * 1000, repository.replacedSessions.single().durationMillis)
    assertEquals(1, repository.replacedSessions.single().fromPage)
    assertEquals(10, repository.replacedSessions.single().toPage)
    assertEquals("123", repository.replacedSessions.single().remoteSessionId)

  }
  @Test("kavita dirty push maps internal ten step rating to half star rating") func test02()
    async throws
  {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 7, reviewText: "Keep it")],
    )
    let api = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))

    try await pushDirtyKavitaJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertEquals(77, api.updatedRatingSeriesId)
    assertEquals(42, api.updatedRatingChapterId)
    assertEquals(3.5, api.updatedRating ?? -1, 0.0001)
    assertEquals("Keep it", api.updatedReviewBody)
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[item.id])

  }
  @Test("kavita pull restores legacy Yabai rating metadata and strips marker from review text")
  func test03() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository()

    try await pullKavitaJournalCache(
      api: FakeKavitaApi(
        currentUserId: 1,
        reviews: [
          KavitaUserReviewDto(
            id: 9, body: "Keep it\n\nYABAI_JOURNAL:{\"v\":1,\"rating\":10}", chapterId: 42,
            rating: 0, createdUtc: "2026-04-20T12:00:00Z")
        ],
      ),
      accessToken: "token",
      libraries: [],
      entries: [KavitaChapterCatalogEntry(item: item, progress: nil)],
      journalRepository: repository,
    )

    assertEquals(10, repository.replacedEntries.single().rating)
    assertEquals("Keep it", repository.replacedEntries.single().reviewText)

  }
  @Test("kavita pull restores marker only rating as blank review") func test04() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository()

    try await pullKavitaJournalCache(
      api: FakeKavitaApi(
        currentUserId: 1,
        reviews: [
          KavitaUserReviewDto(
            id: 9, body: "YABAI_JOURNAL:{\"v\":1,\"rating\":8}", chapterId: 42, rating: 0,
            createdUtc: "2026-04-20T12:00:00Z")
        ],
      ),
      accessToken: "token",
      libraries: [],
      entries: [KavitaChapterCatalogEntry(item: item, progress: nil)],
      journalRepository: repository,
    )

    assertEquals(8, repository.replacedEntries.single().rating)
    assertEquals("", repository.replacedEntries.single().reviewText)

  }
  @Test("kavita dirty push rating only entry updates native rating without deleting missing review")
  func test05() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 9, reviewText: "")],
    )
    let api = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))

    try await pushDirtyKavitaJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertEquals(4.5, api.updatedRating ?? -1, 0.0001)
    assertEquals(nil, api.updatedReviewBody)
    assertEquals(nil, api.deletedReviewChapterId)
    assertEquals(["update-rating:42:4.5"], api.calls)
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[item.id])

  }
  @Test(
    "kavita dirty push rating only entry deletes known existing review before updating native rating"
  ) func test06() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository(
      dirtyEntries: [
        journalEntry(
          item: item,
          rating: 9,
          reviewText: "",
          remoteEntryId: "13",
        )
      ],
    )
    let api = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))

    try await pushDirtyKavitaJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertEquals(4.5, api.updatedRating ?? -1, 0.0001)
    assertEquals(42, api.deletedReviewChapterId)
    assertEquals(["delete-review:42", "update-rating:42:4.5"], api.calls)
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[item.id])

  }
  @Test("kavita pull restores native rating for likely history chapter without review")
  func test07() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository()
    let api = FakeKavitaApi(
      currentUserId: 1,
      historyByLibrary: [
        4: [
          KavitaReadingHistoryItemDto(
            sessionId: 123,
            chapters: [
              KavitaReadingHistoryChapterItemDto(chapterId: 42, endTimeUtc: "2026-04-21T10:30:00Z")
            ])
        ]
      ],
      chapterDetails: [
        42: KavitaChapterDetailPlusDto(rating: 4.5, hasBeenRated: true)
      ],
    )

    try await pullKavitaJournalCache(
      api: api,
      accessToken: "token",
      libraries: [
        Library(
          id: "kavita:library:4", sourceType: SourceType.KAVITA, title: "Library", remoteId: "4",
          contentType: LibraryContentType.COMICS)
      ],
      entries: [KavitaChapterCatalogEntry(item: item, progress: nil)],
      journalRepository: repository,
    )

    assertEquals([42], api.requestedChapterDetailIds)
    assertEquals(9, repository.replacedEntries.single().rating)
    assertEquals("", repository.replacedEntries.single().reviewText)
    assertEquals(nil, repository.replacedJournalEntryReplacementItemIds)
    assertEquals(true, repository.replacedPreserveRatingOnlyEntriesWhenIncomingMissing)
    assertEquals(
      ModelStringSet([item.id]), repository.replacedRatingOnlyPreservationExcludedItemIds)

  }
  @Test("kavita pull only fetches native ratings for likely journal chapters") func test08()
    async throws
  {

    let historyItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let unrelatedItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "43")
    let repository = RecordingJournalRepository()
    let api = FakeKavitaApi(
      currentUserId: 1,
      historyByLibrary: [
        4: [
          KavitaReadingHistoryItemDto(
            sessionId: 123,
            chapters: [
              KavitaReadingHistoryChapterItemDto(chapterId: 42, endTimeUtc: "2026-04-21T10:30:00Z")
            ])
        ]
      ],
      chapterDetails: [
        42: KavitaChapterDetailPlusDto(rating: 4, hasBeenRated: true),
        43: KavitaChapterDetailPlusDto(rating: 5, hasBeenRated: true),
      ],
    )

    try await pullKavitaJournalCache(
      api: api,
      accessToken: "token",
      libraries: [
        Library(
          id: "kavita:library:4", sourceType: SourceType.KAVITA, title: "Library", remoteId: "4",
          contentType: LibraryContentType.COMICS)
      ],
      entries: [
        KavitaChapterCatalogEntry(item: historyItem, progress: nil),
        KavitaChapterCatalogEntry(item: unrelatedItem, progress: nil),
      ],
      journalRepository: repository,
    )

    assertEquals([42], api.requestedChapterDetailIds)
    assertEquals([historyItem.id], repository.replacedEntries.map(\.itemId))
    assertEquals(nil, repository.replacedJournalEntryReplacementItemIds)
    assertEquals(
      ModelStringSet([historyItem.id]), repository.replacedRatingOnlyPreservationExcludedItemIds)

  }
  @Test("kavita pull does not exclude failed native rating lookups from rating preservation")
  func test09() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository()
    let api = FakeKavitaApi(
      currentUserId: 1,
      historyByLibrary: [
        4: [
          KavitaReadingHistoryItemDto(
            sessionId: 123,
            chapters: [
              KavitaReadingHistoryChapterItemDto(chapterId: 42, endTimeUtc: "2026-04-21T10:30:00Z")
            ])
        ]
      ],
      chapterDetailFailures: [42: KavitaError("detail unavailable")],
    )

    try await pullKavitaJournalCache(
      api: api,
      accessToken: "token",
      libraries: [
        Library(
          id: "kavita:library:4", sourceType: SourceType.KAVITA, title: "Library", remoteId: "4",
          contentType: LibraryContentType.COMICS)
      ],
      entries: [KavitaChapterCatalogEntry(item: item, progress: nil)],
      journalRepository: repository,
    )

    assertEquals([42], api.requestedChapterDetailIds)
    assertEquals([ItemJournalEntry](), repository.replacedEntries)
    assertEquals(true, repository.replacedPreserveRatingWhenIncomingBlank)
    assertEquals(true, repository.replacedPreserveRatingOnlyEntriesWhenIncomingMissing)
    assertEquals(ModelStringSet(), repository.replacedRatingOnlyPreservationExcludedItemIds)

  }
  @Test("kavita pull falls back to finished progress when history is unavailable") func test10()
    async throws
  {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository()
    let api = FakeKavitaApi(currentUserId: 1)

    try await pullKavitaJournalCache(
      api: api,
      accessToken: "token",
      libraries: [
        Library(
          id: "kavita:library:4", sourceType: SourceType.KAVITA, title: "Library", remoteId: "4",
          contentType: LibraryContentType.COMICS)
      ],
      entries: [
        KavitaChapterCatalogEntry(
          item: item,
          progress: ReadingProgress(
            itemId: item.id, locatorType: LocatorType.PAGE, page: 20, percent: 1.0,
            isFinished: true, updatedAtEpochMillis: 1_777_400_000_000))
      ],
      journalRepository: repository,
    )

    assertEquals(JournalReadingEventType.FINISHED, repository.replacedEvents.single().eventType)
    assertEquals(item.id, repository.replacedEvents.single().itemId)
    assertEquals(1.0, repository.replacedEvents.single().toPercent ?? -1.0, 0.0001)

  }
  @Test("kavita pull preserves cached reviews when review lookup fails") func test11() async throws
  {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository()

    try await pullKavitaJournalCache(
      api: FakeKavitaApi(
        currentUserId: 1,
        reviewFailure: KavitaError("reviews unavailable"),
      ),
      accessToken: "token",
      libraries: [],
      entries: [KavitaChapterCatalogEntry(item: item, progress: nil)],
      journalRepository: repository,
    )

    assertEquals(true, repository.replacedPreserveReviewFieldsWhenIncomingBlank)

  }
  @Test("kavita pull preserves cached events when any reading history lookup fails") func test12()
    async throws
  {

    let failedItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
      .copy { $0.libraryId = "kavita:library:4" }
    let successfulItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "43")
      .copy { $0.libraryId = "kavita:library:5" }
    let repository = RecordingJournalRepository()

    try await pullKavitaJournalCache(
      api: FakeKavitaApi(
        currentUserId: 1,
        historyFailuresByLibrary: [4: KavitaError("history unavailable")],
      ),
      accessToken: "token",
      libraries: [
        Library(
          id: "kavita:library:4", sourceType: SourceType.KAVITA, title: "Library", remoteId: "4",
          contentType: LibraryContentType.COMICS),
        Library(
          id: "kavita:library:5", sourceType: SourceType.KAVITA, title: "Library 2", remoteId: "5",
          contentType: LibraryContentType.COMICS),
      ],
      entries: [
        KavitaChapterCatalogEntry(item: failedItem, progress: nil),
        KavitaChapterCatalogEntry(
          item: successfulItem,
          progress: ReadingProgress(
            itemId: successfulItem.id, locatorType: LocatorType.PAGE, page: 20, percent: 1.0,
            isFinished: true, updatedAtEpochMillis: 1_777_400_000_000)),
      ],
      journalRepository: repository,
    )

    assertEquals(true, repository.replacedPreserveReadingEventsWhenIncomingIncomplete)
    assertEquals(
      ModelStringSet([successfulItem.id]), repository.replacedReadingEventReplacementItemIds)
    assertEquals(successfulItem.id, repository.replacedEvents.single().itemId)

  }
  @Test("kavita pull does not insert progress fallback events when history lookup fails")
  func test13() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
      .copy { $0.libraryId = "kavita:library:4" }
    let repository = RecordingJournalRepository()

    try await pullKavitaJournalCache(
      api: FakeKavitaApi(
        currentUserId: 1,
        historyFailuresByLibrary: [4: KavitaError("history unavailable")],
      ),
      accessToken: "token",
      libraries: [
        Library(
          id: "kavita:library:4", sourceType: SourceType.KAVITA, title: "Library", remoteId: "4",
          contentType: LibraryContentType.COMICS)
      ],
      entries: [
        KavitaChapterCatalogEntry(
          item: item,
          progress: ReadingProgress(
            itemId: item.id, locatorType: LocatorType.PAGE, page: 20, percent: 1.0,
            isFinished: true, updatedAtEpochMillis: 1_777_400_000_000))
      ],
      journalRepository: repository,
    )

    assertEquals(true, repository.replacedPreserveReadingEventsWhenIncomingIncomplete)
    assertEquals(ModelStringSet(), repository.replacedReadingEventReplacementItemIds)
    assertTrue(repository.replacedEvents.isEmpty)

  }
  @Test(
    "kavita dirty push clears remote rating without deleting missing review when local rating is null"
  ) func test14() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: nil, reviewText: "")],
    )
    let api = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))

    try await pushDirtyKavitaJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertEquals(0, api.updatedRating ?? -1, 0.0001)
    assertEquals(nil, api.deletedReviewChapterId)
    assertEquals(["update-rating:42:0.0"], api.calls)
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[item.id])

  }
  @Test("kavita dirty push clears known remote review when local rating is null") func test15()
    async throws
  {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository(
      dirtyEntries: [
        journalEntry(
          item: item,
          rating: nil,
          reviewText: "",
          remoteEntryId: "13",
        )
      ],
    )
    let api = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))

    try await pushDirtyKavitaJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertEquals(0, api.updatedRating ?? -1, 0.0001)
    assertEquals(42, api.deletedReviewChapterId)
    assertEquals(["update-rating:42:0.0", "delete-review:42"], api.calls)
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[item.id])

  }
  @Test("kavita dirty push marks unresolved catalog entry clean without retry failure")
  func test16() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 7, reviewText: "Keep it")],
    )

    let failures = try await pushDirtyKavitaJournalEntries(
      api: FakeKavitaApi(),
      accessToken: "token",
      entries: [],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertTrue(failures.isEmpty)
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[item.id])

  }
  @Test("kavita dirty push leaves entries outside a pending flush batch dirty") func test17()
    async throws
  {

    let flushedItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let otherItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "43")
    let repository = RecordingJournalRepository(
      dirtyEntries: [
        journalEntry(item: flushedItem, rating: 7, reviewText: "In the batch"),
        journalEntry(item: otherItem, rating: 8, reviewText: "Not in the batch"),
      ],
    )
    let api = FakeKavitaApi(chapterInfo: KavitaChapterInfoDto(seriesId: 77))

    let failures = try await pushDirtyKavitaJournalEntries(
      api: api,
      accessToken: "token",
      entries: [flushedItem],
      journalRepository: repository,
      itemsAreWholeCatalog: false,
    )

    assertTrue(failures.isEmpty)
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[flushedItem.id])
    assertEquals(nil, repository.markedSyncStates[otherItem.id])
    assertEquals(42, api.updatedRatingChapterId)

  }
  @Test("kavita dirty push marks chapter info failures failed and continues") func test18()
    async throws
  {

    let failingItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let successfulItem = readableItem(sourceType: SourceType.KAVITA, remoteId: "43")
    let repository = RecordingJournalRepository(
      dirtyEntries: [
        journalEntry(item: failingItem, rating: 7, reviewText: "Will fail"),
        journalEntry(item: successfulItem, rating: 8, reviewText: "Will push"),
      ],
    )
    let api = FakeKavitaApi(
      chapterInfo: KavitaChapterInfoDto(seriesId: 77),
      chapterInfoFailures: ["42": KavitaError("chapter lookup failed")],
    )

    try await pushDirtyKavitaJournalEntries(
      api: api,
      accessToken: "token",
      entries: [failingItem, successfulItem],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertEquals(SyncState.FAILED, repository.markedSyncStates[failingItem.id])
    assertEquals(SyncState.CLEAN, repository.markedSyncStates[successfulItem.id])
    assertEquals(43, api.updatedRatingChapterId)

  }
  @Test(
    "kavita dirty push throws an unreachable server so the address failover can try the other address"
  ) func test19() async throws {

    let item = readableItem(sourceType: SourceType.KAVITA, remoteId: "42")
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 7, reviewText: "Unreachable")],
    )
    let api = FakeKavitaApi(
      chapterInfo: KavitaChapterInfoDto(seriesId: 77),
      chapterInfoFailures: ["42": URLError(.cannotConnectToHost)],
    )

    var thrown: (any Error)?
    do {
      try await pushDirtyKavitaJournalEntries(
        api: api,
        accessToken: "token",
        entries: [item],
        journalRepository: repository,
        itemsAreWholeCatalog: true,
      )
    } catch { thrown = error }

    assertEquals(URLError.Code.cannotConnectToHost, (thrown as? URLError)?.code)
    assertEquals(nil, repository.markedSyncStates[item.id])

  }
}
