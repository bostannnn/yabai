import CoreModel
import FeatureDownloads
import FeatureReaderCore
import Foundation
import Testing

@testable import AppCore
@testable import DataRepository

@MainActor final class AppPendingSyncAddedTest {
  @Test func addedPendingKeysAndFingerprintsKeepSourceAndArtifactButDropSyncState() throws {
    let comic = pendingComic
    let book = pendingBook
    #expect(comic.remoteId == book.remoteId)
    let progress: ModelStringMap<ReaderProgressSnapshot> = [
      comic.id: .init(itemId: comic.id, locatorType: .PAGE, page: 4, syncState: .DIRTY, updatedAtEpochMillis: 123),
      book.id: .init(itemId: book.id, locatorType: .CFI, cfi: "epubcfi(/6/8!/4/2:12)",
                     syncState: .DIRTY, updatedAtEpochMillis: 123),
    ]
    let session = pendingSession(book)
    let journal = JournalSnapshot(
      sessions: [session, session.copy { $0.id = "session:2"; $0.syncState = .FAILED }],
      entries: [pendingEntry(comic), pendingEntry(book)])
    let keys = pendingSyncKeys(progressByItemId: progress, journalSnapshot: journal)
    #expect(keys.map(\.sortKey) == [
      "JOURNAL_ENTRY:grimmory:item:pending:200:FAILED", "JOURNAL_ENTRY:kavita:item:pending:200:FAILED",
      "PROGRESS:grimmory:item:pending:123:DIRTY", "PROGRESS:kavita:item:pending:123:DIRTY",
      "READING_SESSION:grimmory:item:pending:400:DIRTY", "READING_SESSION:grimmory:item:pending:400:FAILED",
    ])
    let auto = keys.toAutoFlushKeys()
    #expect(auto == pendingRemoteArtifactAutoFlushKeys(progressByItemId: progress, journalSnapshot: journal))
    #expect(auto.count == 5)
    let bySource = AppRemoteArtifactAutoFlushPolicy().fingerprintsBySource(
      pendingKeys: auto, remoteItems: [comic, book, comic])
    #expect(bySource.keys == [.KAVITA, .GRIMMORY])
    #expect(bySource[.KAVITA]?.parts == [
      "JOURNAL_ENTRY:kavita:item:pending:200", "PROGRESS:kavita:item:pending:123",
    ].map(textKey))
    #expect(bySource[.GRIMMORY]?.parts == [
      "JOURNAL_ENTRY:grimmory:item:pending:200", "PROGRESS:grimmory:item:pending:123",
      "READING_SESSION:grimmory:item:pending:400",
    ].map(textKey))
  }

  @Test func addedLiteralIdsStayDistinctInKeysSummaryAndFingerprints() {
    let books = ["é", "e\u{301}"].map { suffix in
      pendingComic.copy { $0.id = "kavita:item:" + suffix }
    }
    let snapshot = JournalSnapshot(entries: books.map { pendingEntry($0) })
    let keys = pendingJournalKeys(snapshot)
    #expect(keys.resolvableIn(books).count == 2)
    #expect(keys.toAutoFlushKeys().count == 2)
    let summary = buildPendingRemoteSyncSummary(
      progressByItemId: [:], journalSnapshot: snapshot, catalogItems: books,
      reachabilityBySource: [:], attemptsBySource: [:])
    #expect(summary.totalCount == 2)
    #expect(summary.groups.first?.items.map { textKey($0.itemId) } == books.reversed().map { textKey($0.id) })
  }

  @Test func addedSourceThrottleDropsSecondAttemptThenAcceptsNewPageAtBoundary() async throws {
    let h = PendingHarness()
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    h.clock.advance(14_999)
    h.save(page: 5, at: 124)
    // Stop exactly at debounce. The normal extra 100 ms would fire the new
    // 1 ms retry while the policy clock is still frozen before its deadline.
    try await h.waitForWindow()
    h.clock.elapsed.update { $0 += 1_500 }
    try await pendingUntil { h.clock.retryDelays.value == [1] }
    #expect(h.sync.invocations == [[h.item.id]])
    h.clock.advance(1)
    h.save(page: 6, at: 125)
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id], [h.item.id]])
    #expect(try h.singleGroup().lastAttempt?.attemptedAtEpochMillis == 16_000)
  }

  @Test func addedStartupWaitsForBothHydrationsThenObserverRetriesOnReconnect() async throws {
    let h = PendingHarness(startupComic, connection: .Offline, isStartup: true)
    defer { h.scope.cancel() }
    h.store.isHydratedFlow.set(false)
    h.catalog.isHydratedFlow.set(false)
    let retry = h.retry()
    h.observe()
    try await h.advance1600()
    #expect(h.reports.isEmpty)
    h.catalog.isHydratedFlow.set(true)
    try await h.advance1600()
    #expect(h.reports.isEmpty)
    h.store.isHydratedFlow.set(true)
    try await retry.value
    #expect(h.reports == [[]])
    #expect(h.sync.invocations.isEmpty)
    h.connectivity.markReachable(.KAVITA)
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id]])
  }

  @Test func addedCFIAtEndHoldsJournalSessionUntilExitAndFlushesRetainedBook() async throws {
    let book = pendingBook
    let h = PendingHarness(
      book, items: [], locator: .init(locatorType: .CFI, cfi: "epubcfi(/6/18!/4/2:42)", percent: 0.995),
      snapshot: .init(sessions: [pendingSession(book)]))
    defer { h.scope.cancel() }
    h.coordinator.retainProgressItem(item: book)
    let lease = h.reader.beginReaderSession(itemId: book.id)
    h.observe()
    try await h.advance1600()
    #expect(h.sync.invocations.isEmpty)
    #expect(h.journalPusher.calls.withLock { $0.isEmpty })
    #expect(try h.singleGroup().queuedCount == 2)
    lease.close()
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[book.id]])
    let call = try persistenceSingle(h.journalPusher.calls.withLock { $0 })
    #expect(call.0 == .GRIMMORY)
    #expect(call.1 == [book.id])
  }

  @Test func addedDebounceResetsAt1499AndUsesLatestPageAndSession() async throws {
    let h = PendingHarness()
    defer { h.scope.cancel() }
    h.observe()
    try await h.waitForWindow()
    h.clock.elapsed.set(1_499)
    h.save(page: 7, at: 999)
    try await h.waitForWindow()
    h.journal.snapshot.set(.init(sessions: [pendingSession(h.item)]))
    try await h.waitForWindow()
    h.clock.elapsed.set(2_998)
    #expect(h.summaries.isEmpty)
    h.clock.elapsed.set(2_999)
    try await pendingUntil { !h.reports.isEmpty }
    #expect(h.sync.invocations == [[h.item.id]])
    let group = try h.singleGroup()
    #expect(group.items.map(\.updatedAtEpochMillis) == [999, 400])
    #expect(h.summaries.first?.groups.first?.lastAttempt == nil)
    #expect(group.lastAttempt?.attemptedAtEpochMillis == 1_000)
  }

  @Test func addedCancelledProgressAndJournalHTTPPushReportNothing() async throws {
    for cancelProgress in [true, false] {
      let h = PendingHarness(
        failure: cancelProgress ? URLError(.cancelled) : nil,
        journalFailure: cancelProgress ? nil : URLError(.cancelled))
      defer { h.scope.cancel() }
      let task = h.explicit()
      await #expect(throws: CancellationError.self) { try await task.value }
      #expect(h.reports.isEmpty)
      #expect(h.connectivity.reachabilityFor(.KAVITA) == .Online)
      #expect(h.journalPusher.calls.withLock { $0.count } == (cancelProgress ? 0 : 1))
    }
  }

  @Test func addedCancelledScopeDuringPushNeverPublishesAttemptOrFailure() async throws {
    let h = PendingHarness(paused: true)
    let observation = h.observe()
    try await h.waitForWindow()
    h.clock.elapsed.set(1_500)
    try await pendingUntil { !h.sync.invocations.isEmpty }
    h.scope.cancel()
    await #expect(throws: CancellationError.self) { try await observation.value }
    #expect(h.reports.isEmpty)
    #expect(try h.singleGroup().lastAttempt == nil)
  }

  private var state = AppUiState()
  @Test func addedOfflineQueueAndOnlineFailureUseSeparateNoticePathsAndDismissById() {
    let controller = AppProgressSyncNoticeController()
    let update: AppUiStateUpdater = { self.state = $0(self.state) }
    let offline = SourceProgressSyncFailure(
      sourceType: .KAVITA, throwable: RemoteSourceUnavailableException(sourceType: .KAVITA),
      artifact: .PROGRESS)
    controller.reportFailures(failures: [offline], updateState: update)
    #expect(state.progressSyncNotice == nil)
    let rejected = SourceProgressSyncFailure(
      sourceType: .GRIMMORY, throwable: PendingError("Rejected"), artifact: .READING_SESSION)
    controller.reportFailures(failures: [offline, rejected], updateState: update)
    #expect(state.progressSyncNotice == .init(
      id: 1, message: "Couldn't send your reading sessions to Grimmory", reason: "Rejected"))
    controller.dismissNotice(noticeId: 2, stateProvider: { self.state }, updateState: update)
    #expect(state.progressSyncNotice?.id == 1)
    controller.dismissNotice(noticeId: 1, stateProvider: { self.state }, updateState: update)
    #expect(state.progressSyncNotice == nil)
  }
}

extension AppPendingSyncAddedTest {
  @Test func explicitBackgroundFlushDoesNotDuplicateSameTurnReaderExit() async throws {
    let h = PendingHarness(
      pendingBook, locator: .init(locatorType: .CFI, cfi: "epubcfi(/6/18!/4/2:42)", percent: 0.995),
      snapshot: .init(sessions: [pendingSession(pendingBook)]))
    defer { h.scope.cancel() }
    let lease = h.reader.beginReaderSession(itemId: h.item.id)
    let background = h.explicit()
    lease.close()
    let exit = h.explicit(leaving: true)
    try await background.value
    try await exit.value
    #expect(h.sync.invocations == [[h.item.id]])
    let journal = try persistenceSingle(h.journalPusher.calls.withLock { $0 })
    #expect(journal.0 == .GRIMMORY)
    #expect(journal.1 == [h.item.id])
  }

  @Test func explicitFlushReservesPageFourBeforeReturningWithGatedPush() async throws {
    let h = PendingHarness(pendingComic, paused: true)
    defer { h.scope.cancel() }
    let keys = pendingRemoteArtifactAutoFlushKeys(
      progressByItemId: h.store.progressByItemIdFlow.value, journalSnapshot: .init())
    #expect(h.policy.eligibleItemsForAutomaticFlush(pendingKeys: keys, remoteItems: [h.item]) == [h.item])
    let job = h.explicit()
    #expect(h.policy.eligibleItemsForAutomaticFlush(pendingKeys: keys, remoteItems: [h.item]).isEmpty)
    try await pendingUntil { !h.sync.invocations.isEmpty }
    h.sync.gate.open()
    try await job.value
  }

  @Test func explicitFlushChecksReaderHoldAfterDelayedJournalEmission() async throws {
    let writes = AsyncThrowingStream<JournalSnapshot, Error>.makeStream()
    let subscribed = CurrentValueFlow(false)
    let h = PendingHarness(
      pendingBook, locator: .init(locatorType: .PERCENT, percent: 1),
      delayedJournal: ModelFlow {
        subscribed.set(true)
        return writes.stream
      })
    defer { h.scope.cancel() }
    let lease = h.reader.beginReaderSession(itemId: h.item.id)
    let job = h.explicit()
    try await pendingUntil { subscribed.value }
    lease.close()
    writes.continuation.yield(.init())
    writes.continuation.finish()
    try await job.value
    #expect(h.sync.invocations == [[h.item.id]])
  }

  @Test func addedExplicitFlushSamplesProgressBeforeReturningToCaller() async throws {
    let h = PendingHarness()
    defer { h.scope.cancel() }
    let job = h.explicit()
    h.store.clearProgress(itemId: h.item.id)
    try await job.value
    #expect(h.sync.invocations == [[h.item.id]])
    #expect(h.reports == [[]])
  }

  @Test func addedStartupRecordsUnfilteredTimeoutBeforeSuppressingDownloadedFailure() async throws {
    let h = PendingHarness(startupComic, stored: true, failure: URLError(.timedOut), isStartup: true)
    defer { h.scope.cancel() }
    let job = h.startup.retryAfterHydration(
      scope: h.scope, onSyncFailures: { h.reports.append($0) },
      onSyncAttempt: { sources, failures, items in
        #expect(h.reports.isEmpty)
        #expect(sources == [.KAVITA])
        #expect(items == [startupComic])
        #expect(h.connectivity.reachabilityFor(.KAVITA) == .Offline)
        let failure = try persistenceSingle(failures)
        #expect((failure.throwable as? URLError)?.code == .timedOut)
        #expect(failure.artifact == .PROGRESS)
        try await h.coordinator.recordRemoteSyncAttempt(
          attemptedSourceTypes: sources, failures: failures, attemptedItems: items)
      })
    try await job.value
    #expect(h.reports == [[]])
    h.observe()
    try await h.advance1600()
    #expect(try h.singleGroup().lastAttempt?.artifact == .PROGRESS)
    h.connectivity.markReachable(.KAVITA)
    try await h.advance1600()
    #expect(h.sync.invocations == [[h.item.id]])
  }

  @Test func addedJournalOnlyBookFlushesWithoutProgressAndUsesJournalNoticeLabel() async throws {
    let h = PendingHarness(
      pendingBook, snapshot: .init(entries: [pendingEntry(pendingBook)]),
      journalFailure: PendingError("Review rejected"))
    defer { h.scope.cancel() }
    h.store.clearProgress(itemId: h.item.id)
    h.observe()
    try await h.advance1600(push: true)
    let group = try h.singleGroup()
    #expect(group.items.map(\.artifact) == [.JOURNAL_ENTRY])
    #expect(group.lastAttempt?.errorMessage == "Review rejected")
    let calls = h.journalPusher.calls.withLock { $0 }
    #expect(try persistenceSingle(calls).1 == [pendingBook.id])
    let failure = try persistenceSingle(persistenceSingle(h.reports))
    // The test pusher supports two artifacts. The use case leaves its failure unlabelled.
    #expect(failure.artifact == nil)
    AppProgressSyncNoticeController().reportFailures(
      failures: [failure.copy { $0.artifact = .JOURNAL_ENTRY }],
      updateState: { self.state = $0(self.state) })
    #expect(state.progressSyncNotice?.message == "Couldn't send your journal to Grimmory")
  }
}

extension AppPendingSyncAddedTest {
  @Test func addedPageChangeDuringPushWaitsForCollectorAndKeepsLatestSummary() async throws {
    let h = PendingHarness(paused: true)
    defer { h.scope.cancel() }
    h.observe()
    try await h.waitForWindow()
    h.clock.elapsed.set(1_500)
    try await pendingUntil { !h.sync.invocations.isEmpty }
    h.save(page: 5, at: 456)
    h.clock.elapsed.set(3_100)
    #expect(h.reports.isEmpty)
    #expect(h.clock.registrations.value == 1)
    h.sync.gate.open()
    try await pendingUntil { h.reports.count == 1 }
    try await h.advance1600()
    #expect(h.sync.invocations == [[h.item.id]])
    #expect(try h.singleGroup().items.first?.updatedAtEpochMillis == 456)
  }
}
