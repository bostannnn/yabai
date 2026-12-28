import CoreModel
import CoreNetwork
import Foundation
import Synchronization
import Testing

@testable import DataGrimmory

struct GrimmoryJournalSyncSupportTest {
  @Test func replacementUsesSnapshotFromBeforeNotebookRequest() async throws {
    let item = readableItem(remoteId: "88")
    let old = journalEntry(item: item, rating: 7, reviewText: "old").copy { $0.syncState = .CLEAN }
    let repository = RecordingJournalRepository()
    let api = FakeGrimmoryApi()
    await repository.onCleanRead { await api.requestedNotebookTypes.isEmpty ? [old] : [] }
    try await pullGrimmoryJournalCache(
      api: api, accessToken: "test", entries: [], journalRepository: repository)
    #expect(await api.requestedNotebookTypes == ["NOTE"])
    let pull = await repository.pullAtReplacement
    #expect(pull?.source == .GRIMMORY)
    #expect(pull?.clean[item.id] == old)
  }

  @Test(arguments: [false, true])
  func cancellationAfterAcceptanceDoesNotResendUpload(review: Bool) async throws {
    let item = readableItem(remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: review ? [journalEntry(item: item, rating: 8, reviewText: "Review")] : [],
      dirtySessions: review ? [] : [journalSession(item: item)])
    let api = FakeGrimmoryApi()
    await api.cancelAfterNextUpload()
    let sync = Task {
      try await pushDirtyGrimmoryJournalEntries(
        api: api, accessToken: "sync", entries: [item], journalRepository: repository,
        itemsAreWholeCatalog: true)
    }
    await #expect(throws: CancellationError.self) { try await sync.value }
    try await pushDirtyGrimmoryJournalEntries(
      api: api, accessToken: "background", entries: [item], journalRepository: repository)
    if review {
      #expect(await api.createdNoteCount == 1)
      #expect(await repository.remoteReviewNoteIds[item.id] == "2")
    } else {
      #expect(await api.createdReadingSessions.count == 1)
    }
  }

  @Test func concurrentUploadsSendFirstReviewAndReadingSessionOnce() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 8, reviewText: "New review")],
      dirtySessions: [journalSession(item: item)])
    let api = FakeGrimmoryApi()
    await api.allowOverlap()
    async let sync = pushDirtyGrimmoryJournalEntries(
      api: api, accessToken: "sync", entries: [item], journalRepository: repository,
      itemsAreWholeCatalog: true)
    async let background = pushDirtyGrimmoryJournalEntries(
      api: api, accessToken: "background", entries: [item], journalRepository: repository)
    let failures = try await (sync, background)
    #expect(failures.0.isEmpty && failures.1.isEmpty)
    #expect(await api.createdNoteCount == 1)
    #expect(await api.createdReadingSessions.count == 1)
  }

  @Test(arguments: [false, true])
  func defaultSettlementKeepsEditAndAppliesNoteChange(deleting: Bool) async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let uploaded = journalEntry(item: item, rating: 8, reviewText: deleting ? "" : "old")
      .copy { $0.remoteReviewNoteId = deleting ? "9" : nil }
    let repository = RecordingJournalRepository(dirtyEntries: [uploaded.copy { $0.reviewText = "new" }])
    let id: String? = deleting ? nil : "12"
    try await repository.settleJournalEntry(uploaded: uploaded, syncState: .CLEAN, note: .replace(id))
    let ids = await repository.remoteReviewNoteIds
    #expect(ids.keys.contains(item.id))
    #expect((ids[item.id] ?? nil) == id)
    #expect(await repository.markedSyncStates.isEmpty)
  }

  @Test("grimmory pull imports sessions without scanning per-book notes")
  func grimmoryPullImportsSessionsWithoutScanningPerBookNotes() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let otherItem = readableItem(sourceType: .GRIMMORY, remoteId: "89", format: .EPUB)
    let repository = RecordingJournalRepository()
    let api = FakeGrimmoryApi(
      sessionsByBook: [
        "88": [
          GrimmoryReadingSessionDto(
            id: 10,
            startTime: "2026-04-21T10:00:00Z",
            endTime: "2026-04-21T10:30:00Z",
            startProgress: 25,
            endProgress: 100,
          )
        ]
      ],
      sessionFailuresByBook: ["89": GrimmoryError("session fetch failed")],
    )

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item,
          progress: nil,
          personalRating: 7,
          dateFinished: "2026-04-21T10:30:00Z",
          lastReadTime: "2026-04-21T10:30:00Z",
        ),
        GrimmoryBookCatalogEntry(
          item: otherItem,
          progress: nil,
          personalRating: 6,
          lastReadTime: "2026-04-21T11:30:00Z",
        ),
      ],
      journalRepository: repository,
    )

    assertTrue(await api.requestedNotesForBooks.isEmpty)
    assertEquals(["88", "89"], await api.requestedSessionsForBooks.sorted())
    assertEquals([7, 6], await repository.replacedEntries.map { entry in entry.rating })
    assertEquals(["", ""], await repository.replacedEntries.map { entry in entry.reviewText })
    assertEquals(.FINISHED, await repository.replacedEvents.single().eventType)
    assertEquals(1.0, await repository.replacedEvents.single().toPercent ?? -1.0, 0.0001)
    assertEquals(30 * 60 * 1000, await repository.replacedSessions.single().durationMillis)
    assertEquals(0.25, await repository.replacedSessions.single().fromPercent ?? -1.0, 0.0001)
    assertEquals(1.0, await repository.replacedSessions.single().toPercent ?? -1.0, 0.0001)
    assertEquals(true, await repository.replacedPreserveReadingEventsWhenIncomingIncomplete)
    assertEquals(true, await repository.replacedPreserveReadingSessionsWhenIncomingIncomplete)
  }

  @Test("grimmory pull accepts alternate session field names and millisecond durations")
  func grimmoryPullAcceptsAlternateSessionFieldNamesAndMillisecondDurations() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository()
    let api = FakeGrimmoryApi(
      sessionsByBook: [
        "88": [
          GrimmoryReadingSessionDto(
            id: 10,
            startTimeSnake: "2026-04-21T10:00:00Z",
            durationMillis: 45 * 60 * 1000,
            startProgressSnake: 10,
            endProgressSnake: 35,
            createdAtSnake: "2026-04-21T10:00:00Z",
          )
        ]
      ],
    )

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item,
          progress: nil,
          lastReadTime: "2026-04-21T10:45:00Z",
        )
      ],
      journalRepository: repository,
    )

    let session = await repository.replacedSessions.single()
    assertEquals(45 * 60 * 1000, session.durationMillis)
    assertEquals(toServerEpochMillisOrNull("2026-04-21T10:00:00Z")!, session.startedAtEpochMillis)
    assertEquals(toServerEpochMillisOrNull("2026-04-21T10:45:00Z")!, session.endedAtEpochMillis)
    assertEquals(0.10, session.fromPercent ?? -1.0, 0.0001)
    assertEquals(0.35, session.toPercent ?? -1.0, 0.0001)
  }

  @Test("grimmory pull recovers reserved review note through notebook search")
  func grimmoryPullRecoversReservedReviewNoteThroughNotebookSearch() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository()
    let api = FakeGrimmoryApi(
      notebookEntries: [
        GrimmoryNotebookEntryDto(
          id: 12,
          type: "NOTE",
          bookId: 88,
          text: GRIMMORY_UNIFIED_READER_REVIEW_TITLE,
          note: "Recovered review",
          chapterTitle: GRIMMORY_UNIFIED_READER_REVIEW_TITLE,
          updatedAt: "2026-04-21T10:30:00",
        ),
        GrimmoryNotebookEntryDto(
          id: 13,
          type: "NOTE",
          bookId: 88,
          text: "ordinary note",
          note: "Do not import",
          chapterTitle: "Chapter 1",
          updatedAt: "2026-04-22T10:30:00",
        ),
      ],
    )

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item,
          progress: nil,
          personalRating: 7,
          lastReadTime: "2026-04-21T11:30:00Z",
        )
      ],
      journalRepository: repository,
    )

    assertEquals(["NOTE"], await api.requestedNotebookTypes)
    assertEquals(GRIMMORY_UNIFIED_READER_REVIEW_TITLE, await api.requestedNotebookSearch)
    assertTrue(await api.requestedNotesForBooks.isEmpty)
    assertEquals(["88"], await api.requestedSessionsForBooks.sorted())
    assertEquals(7, await repository.replacedEntries.single().rating)
    assertEquals("Recovered review", await repository.replacedEntries.single().reviewText)
    assertEquals("12", await repository.replacedEntries.single().remoteReviewNoteId)
    assertEquals(false, await repository.replacedPreserveReviewFieldsWhenIncomingBlank)
  }

  @Test("grimmory pull skips reading session fetch for books without reading activity")
  func grimmoryPullSkipsReadingSessionFetchForBooksWithoutReadingActivity() async throws {
    let unreadItem = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let ratedItem = readableItem(sourceType: .GRIMMORY, remoteId: "89", format: .EPUB)
    let progressedItem = readableItem(sourceType: .GRIMMORY, remoteId: "90", format: .EPUB)
    let repository = RecordingJournalRepository()
    let api = FakeGrimmoryApi()

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: unreadItem,
          progress: nil,
        ),
        GrimmoryBookCatalogEntry(
          item: ratedItem,
          progress: nil,
          personalRating: 8,
        ),
        GrimmoryBookCatalogEntry(
          item: progressedItem,
          progress: ReadingProgress(
            itemId: progressedItem.id,
            locatorType: .PERCENT,
            percent: 0.5,
            updatedAtEpochMillis: 1_777_400_000_000,
          ),
        ),
      ],
      journalRepository: repository,
    )

    assertEquals(["90"], await api.requestedSessionsForBooks.sorted())
    assertEquals([8], await repository.replacedEntries.map { entry in entry.rating })
  }

  @Test("grimmory pull clears cached review when notebook lookup succeeds without reserved note")
  func grimmoryPullClearsCachedReviewWhenNotebookLookupSucceedsWithoutReservedNote() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository()

    try await pullGrimmoryJournalCache(
      api: FakeGrimmoryApi(
        notebookEntries: [
          GrimmoryNotebookEntryDto(
            id: 13,
            type: "NOTE",
            bookId: 88,
            text: "ordinary note",
            note: "Do not import",
            chapterTitle: "Chapter 1",
            updatedAt: "2026-04-22T10:30:00",
          )
        ],
      ),
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item,
          progress: nil,
          personalRating: 7,
          lastReadTime: "2026-04-21T11:30:00Z",
        )
      ],
      journalRepository: repository,
    )

    assertEquals(false, await repository.replacedPreserveReviewFieldsWhenIncomingBlank)
    assertEquals("", await repository.replacedEntries.single().reviewText)
    assertEquals(nil, await repository.replacedEntries.single().remoteReviewNoteId)
  }

  @Test("grimmory pull preserves cached review only when notebook lookup fails")
  func grimmoryPullPreservesCachedReviewOnlyWhenNotebookLookupFails() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository()

    try await pullGrimmoryJournalCache(
      api: FakeGrimmoryApi(
        notebookFailure: GrimmoryError("notebook unavailable"),
      ),
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item,
          progress: nil,
          personalRating: 7,
          lastReadTime: "2026-04-21T11:30:00Z",
        )
      ],
      journalRepository: repository,
    )

    assertEquals(true, await repository.replacedPreserveReviewFieldsWhenIncomingBlank)
  }

  @Test("grimmory pull preserves cached events when sessions are unavailable")
  func grimmoryPullPreservesCachedEventsWhenSessionsAreUnavailable() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let successfulItem = readableItem(sourceType: .GRIMMORY, remoteId: "89", format: .EPUB)
    let repository = RecordingJournalRepository()
    let api = FakeGrimmoryApi(
      sessionFailuresByBook: ["88": GrimmoryError("sessions unavailable")],
    )

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item,
          progress: ReadingProgress(
            itemId: item.id,
            locatorType: .PERCENT,
            percent: 1.0,
            isFinished: true,
            updatedAtEpochMillis: 1_777_400_000_000,
          ),
          dateFinished: "2026-04-21T10:30:00Z",
          lastReadTime: "2026-04-21T10:30:00Z",
        ),
        GrimmoryBookCatalogEntry(
          item: successfulItem,
          progress: ReadingProgress(
            itemId: successfulItem.id,
            locatorType: .PERCENT,
            percent: 1.0,
            isFinished: true,
            updatedAtEpochMillis: 1_777_400_000_000,
          ),
          lastReadTime: "2026-04-21T11:30:00Z",
        ),
      ],
      journalRepository: repository,
    )

    assertEquals(successfulItem.id, await repository.replacedEvents.single().itemId)
    assertEquals(true, await repository.replacedPreserveReadingEventsWhenIncomingIncomplete)
    assertEquals(["88", "89"], await api.requestedSessionsForBooks.sorted())
    assertEquals(
      ModelStringSet([successfulItem.id]), await repository.replacedReadingEventReplacementItemIds)
  }

  @Test("grimmory dirty push updates only the reserved review note")
  func grimmoryDirtyPushUpdatesOnlyTheReservedReviewNote() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [
        journalEntry(item: item, rating: 8, reviewText: "Updated review")
          .copy { $0.remoteReviewNoteId = "2" }
      ],
    )
    let api = FakeGrimmoryApi(
      notesByBook: [
        "88": [
          GrimmoryBookNoteV2Dto(id: 1, selectedText: "ordinary note", noteContent: "Leave me")
        ]
      ],
    )

    try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
    )

    assertEquals(8, await api.updatedRating)
    assertEquals("2", await api.updatedNoteId)
    assertEquals("Updated review", await api.updatedNoteContent)
    assertTrue(await api.requestedNotesForBooks.isEmpty)
    assertTrue(await api.deletedNoteIds.isEmpty)
    assertEquals(.CLEAN, await repository.markedSyncStates[item.id])
  }

  @Test("grimmory dirty push leaves an entry outside its batch for a later push")
  func grimmoryDirtyPushLeavesAnEntryOutsideItsBatchForALaterPush() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let closedBook = readableItem(sourceType: .GRIMMORY, remoteId: "89", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 8, reviewText: "Updated review")],
    )
    let api = FakeGrimmoryApi()

    // A flush after closing another book passes only that book.
    let failures = try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [closedBook],
      journalRepository: repository,
    )

    assertTrue(failures.isEmpty)
    assertTrue(await repository.markedSyncStates.isEmpty)
    assertEquals(nil, await api.updatedRating)
  }

  @Test("grimmory catalog sync stops retrying an entry for a book deleted on the server")
  func grimmoryCatalogSyncStopsRetryingAnEntryForABookDeletedOnTheServer() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 8, reviewText: "Updated review")],
    )
    let api = FakeGrimmoryApi()

    let failures = try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [],
      journalRepository: repository,
      itemsAreWholeCatalog: true,
    )

    assertTrue(failures.isEmpty)
    assertEquals(.CLEAN, await repository.markedSyncStates[item.id])
    assertEquals(nil, await api.updatedRating)
  }

  @Test("grimmory dirty push hands an unreachable server to the address failover")
  func grimmoryDirtyPushHandsAnUnreachableServerToTheAddressFailover() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 8, reviewText: "")],
    )

    let thrown = await caughtError {
      try await pushDirtyGrimmoryJournalEntries(
        api: FakeGrimmoryApi(ratingFailure: URLError(.cannotConnectToHost)),
        accessToken: "token",
        entries: [item],
        journalRepository: repository,
      )
    }

    assertEquals(URLError.Code.cannotConnectToHost, (thrown as? URLError)?.code)
    // Still waiting, for the next address or sync, not failed.
    assertNil(await repository.markedSyncStates[item.id])
  }

  @Test("grimmory refresh pull loads history only for books read since the last pull")
  func grimmoryRefreshPullLoadsHistoryOnlyForBooksReadSinceTheLastPull() async throws {
    let unchanged = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let readAgain = readableItem(sourceType: .GRIMMORY, remoteId: "89", format: .EPUB)
    let repository = RecordingJournalRepository(
      cleanEntries: [
        pulledEntry(item: unchanged, readAt: "2026-04-21T10:30:00Z"),
        pulledEntry(item: readAgain, readAt: "2026-04-20T09:00:00Z"),
      ],
    )
    let api = FakeGrimmoryApi()

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: unchanged, progress: nil, lastReadTime: "2026-04-21T10:30:00Z"),
        GrimmoryBookCatalogEntry(
          item: readAgain, progress: nil, lastReadTime: "2026-04-22T08:00:00Z"),
      ],
      journalRepository: repository,
      changedBooksOnly: true,
    )

    assertEquals(["89"], await api.requestedSessionsForBooks.sorted())
    assertEquals(
      ModelStringSet([readAgain.id]), await repository.replacedReadingEventReplacementItemIds)
    assertEquals(
      ModelStringSet([readAgain.id]), await repository.replacedReadingSessionReplacementItemIds)
    assertEquals([unchanged.id, readAgain.id], await repository.replacedEntries.map(\.itemId))
  }

  @Test("grimmory refresh pull skips the pull when nothing the journal shows changed")
  func grimmoryRefreshPullSkipsThePullWhenNothingTheJournalShowsChanged() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      cleanEntries: [pulledEntry(item: item, readAt: "2026-04-21T10:30:00Z", rating: 7)],
    )
    let api = FakeGrimmoryApi()

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item, progress: nil, personalRating: 7, lastReadTime: "2026-04-21T10:30:00Z")
      ],
      journalRepository: repository,
      changedBooksOnly: true,
    )

    assertTrue(await api.requestedSessionsForBooks.isEmpty)
    assertEquals(nil, await api.requestedNotebookSearch)
    assertEquals(nil, await repository.replacedSourceType)
  }

  @Test("grimmory refresh pull takes a new rating without loading any history")
  func grimmoryRefreshPullTakesANewRatingWithoutLoadingAnyHistory() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      cleanEntries: [pulledEntry(item: item, readAt: "2026-04-21T10:30:00Z", rating: 7)],
    )
    let api = FakeGrimmoryApi()

    try await pullGrimmoryJournalCache(
      api: api,
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(
          item: item, progress: nil, personalRating: 9, lastReadTime: "2026-04-21T10:30:00Z")
      ],
      journalRepository: repository,
      changedBooksOnly: true,
    )

    assertTrue(await api.requestedSessionsForBooks.isEmpty)
    assertEquals([9], await repository.replacedEntries.map(\.rating))
    assertEquals(ModelStringSet(), await repository.replacedReadingEventReplacementItemIds)
  }

  @Test("grimmory pull counts each book's history as it arrives")
  func grimmoryPullCountsEachBookSHistoryAsItArrives() async throws {
    let books = (1...3).map { number in
      readableItem(sourceType: .GRIMMORY, remoteId: "\(number)", format: .EPUB)
    }
    let reports = Mutex<[[Int]]>([])

    try await pullGrimmoryJournalCache(
      api: FakeGrimmoryApi(),
      accessToken: "token",
      entries: books.map { item in
        GrimmoryBookCatalogEntry(item: item, progress: nil, lastReadTime: "2026-04-21T10:30:00Z")
      } + [
        GrimmoryBookCatalogEntry(
          item: readableItem(sourceType: .GRIMMORY, remoteId: "4", format: .EPUB),
          progress: nil,
        )
      ],
      journalRepository: RecordingJournalRepository(),
      onBookHistoryLoaded: { loaded, total in reports.withLock { $0.append([loaded, total]) } },
    )

    // The unread fourth book has no history to load, so it isn't counted.
    assertEquals([[0, 3], [1, 3], [2, 3], [3, 3]], reports.withLock { $0 })
  }

  @Test("grimmory pull leaves a book whose history didn't load due for the next refresh")
  func grimmoryPullLeavesABookWhoseHistoryDidnTLoadDueForTheNextRefresh() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository()

    try await pullGrimmoryJournalCache(
      api: FakeGrimmoryApi(sessionFailuresByBook: ["88": GrimmoryError("session fetch failed")]),
      accessToken: "token",
      entries: [
        GrimmoryBookCatalogEntry(item: item, progress: nil, lastReadTime: "2026-04-21T10:30:00Z")
      ],
      journalRepository: repository,
    )

    assertEquals(nil, await repository.replacedEntries.single().remoteUpdatedAtEpochMillis)
    let nextRefresh = await grimmoryJournalPullScope(
      entries: [
        GrimmoryBookCatalogEntry(item: item, progress: nil, lastReadTime: "2026-04-21T10:30:00Z")
      ],
      storedEntries: await repository.replacedEntries,
    )
    assertEquals(ModelStringSet([item.id]), nextRefresh)
  }

  @Test("grimmory dirty push creates app review note without scanning notes and caches id")
  func grimmoryDirtyPushCreatesAppReviewNoteWithoutScanningNotesAndCachesId() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 8, reviewText: "New review")],
    )
    let api = FakeGrimmoryApi(createdNoteId: 12)

    try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
    )

    assertTrue(await api.requestedNotesForBooks.isEmpty)
    assertEquals("New review", await api.createdNoteContent)
    assertEquals("12", await repository.remoteReviewNoteIds[item.id])
    assertEquals(.CLEAN, await repository.markedSyncStates[item.id])
  }

  @Test("grimmory dirty push updates existing reserved note before creating duplicate")
  func grimmoryDirtyPushUpdatesExistingReservedNoteBeforeCreatingDuplicate() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 8, reviewText: "Retry review")],
    )
    let api = FakeGrimmoryApi(
      notebookEntries: [
        GrimmoryNotebookEntryDto(
          id: 22,
          type: "NOTE",
          bookId: 88,
          text: GRIMMORY_UNIFIED_READER_REVIEW_TITLE,
          note: "Existing remote review",
          chapterTitle: GRIMMORY_UNIFIED_READER_REVIEW_TITLE,
          updatedAt: "2026-04-21T10:30:00",
        )
      ],
      createdNoteId: 12,
    )

    try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
    )

    assertEquals(GRIMMORY_UNIFIED_READER_REVIEW_TITLE, await api.requestedNotebookSearch)
    assertEquals(nil, await api.createdNoteContent)
    assertEquals("22", await api.updatedNoteId)
    assertEquals("Retry review", await api.updatedNoteContent)
    assertEquals("22", await repository.remoteReviewNoteIds[item.id])
    assertEquals(.CLEAN, await repository.markedSyncStates[item.id])
  }

  @Test("grimmory dirty push fails created review note without id")
  func grimmoryDirtyPushFailsCreatedReviewNoteWithoutId() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let repository = RecordingJournalRepository(
      dirtyEntries: [journalEntry(item: item, rating: 8, reviewText: "New review")],
    )
    let api = FakeGrimmoryApi(createdNoteId: nil)

    try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
    )

    assertEquals("New review", await api.createdNoteContent)
    assertEquals(.FAILED, await repository.markedSyncStates[item.id])
    assertTrue(await repository.remoteReviewNoteIds.keys.contains(item.id) == false)
  }

  @Test("grimmory dirty push uploads reading sessions")
  func grimmoryDirtyPushUploadsReadingSessions() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let session = journalSession(item: item)
    let repository = RecordingJournalRepository(
      dirtySessions: [session],
    )
    let api = FakeGrimmoryApi()

    try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
    )

    assertEquals(88, await api.createdReadingSessions.single().bookId)
    assertEquals("EPUB", await api.createdReadingSessions.single().bookType)
    assertEquals(600, await api.createdReadingSessions.single().durationSeconds)
    assertEquals(10, await api.createdReadingSessions.single().startProgress ?? -1, 0.0001)
    assertEquals(40, await api.createdReadingSessions.single().endProgress ?? -1, 0.0001)
    assertEquals(.CLEAN, await repository.markedSessionSyncStates[session.id])
  }

  @Test("grimmory dirty journal-only push skips reading sessions")
  func grimmoryDirtyJournalOnlyPushSkipsReadingSessions() async throws {
    let item = readableItem(sourceType: .GRIMMORY, remoteId: "88", format: .EPUB)
    let session = journalSession(item: item)
    let repository = RecordingJournalRepository(
      dirtySessions: [session],
    )
    let api = FakeGrimmoryApi()

    try await pushDirtyGrimmoryJournalEntries(
      api: api,
      accessToken: "token",
      entries: [item],
      journalRepository: repository,
      pushJournalEntries: true,
      pushReadingSessions: false,
    )

    assertTrue(await api.createdReadingSessions.isEmpty)
    assertTrue(await repository.markedSessionSyncStates.isEmpty)
  }
}
