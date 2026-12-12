import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Testing

@testable import AppCore

@MainActor struct AppPendingProgressFlushCoordinatorTest {
  @Test("catalog availability retries pending progress without new progress mutation")
  func catalogAvailabilityRetriesPendingProgressWithoutNewProgressMutation() async throws {
    let h = PendingHarness(pendingBook, items: [], connection: .Unknown)
    defer { h.scope.cancel() }
    h.observe(catalogItemsProvider: { [] })
    try await h.advance1600()
    #expect(h.sync.invocations.isEmpty)
    h.connectivity.markReachable(.GRIMMORY)
    try await h.waitForWindow()
    h.catalog.items.set([h.item])
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id]])
    #expect(h.reports == [[]])
  }

  @Test("book end in the open reader is uploaded once the reader leaves the book")
  func bookEndInTheOpenReaderIsUploadedOnceTheReaderLeavesTheBook() async throws {
    let h = PendingHarness(pendingBook, locator: .init(locatorType: .PERCENT, percent: 1.0), finished: true)
    defer { h.scope.cancel() }
    let lease = h.reader.beginReaderSession(itemId: h.item.id)
    h.observe()
    try await h.advance1600()
    #expect(h.sync.invocations.isEmpty)
    lease.close()
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id]])
  }

  @Test("place before the end in the open reader is uploaded while reading")
  func placeBeforeTheEndInTheOpenReaderIsUploadedWhileReading() async throws {
    let h = PendingHarness(pendingBook, locator: .init(locatorType: .PERCENT, percent: 0.4))
    defer { h.scope.cancel() }
    let lease = h.reader.beginReaderSession(itemId: h.item.id)
    defer { lease.close() }
    h.observe()
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id]])
  }

  @Test("explicit flush keeps the open book end until the reader is left")
  func explicitFlushKeepsTheOpenBookEndUntilTheReaderIsLeft() async throws {
    let h = PendingHarness(pendingBook, locator: .init(locatorType: .PERCENT, percent: 0.996))
    defer { h.scope.cancel() }
    let lease = h.reader.beginReaderSession(itemId: h.item.id)
    defer { lease.close() }
    try await h.explicit().value
    #expect(h.sync.invocations.isEmpty)
    try await h.explicit(leaving: true).value
    #expect(h.sync.invocations == [[h.item.id]])
  }

  @Test("dirty progress for unknown source waits until source is online")
  func dirtyProgressForUnknownSourceWaitsUntilSourceIsOnline() async throws {
    let h = PendingHarness(connection: .Unknown)
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600()
    #expect(h.sync.invocations.isEmpty)
    #expect(h.reports.isEmpty)
    #expect(h.connectivity.reachabilityFor(.KAVITA) == .Unknown)
    h.connectivity.markReachable(h.item.sourceType)
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id]])
    #expect(h.reports == [[]])
    #expect(h.connectivity.reachabilityFor(.KAVITA) == .Online)
  }

  @Test("reader close flush skips downloaded item when source is unavailable")
  func readerCloseFlushSkipsDownloadedItemWhenSourceIsUnavailable() async throws {
    let h = PendingHarness(connection: .Offline)
    defer { h.scope.cancel() }
    try await h.explicit().value
    #expect(h.sync.invocations.isEmpty)
    #expect(h.reports.isEmpty)
  }

  @Test("reader close flush skips streamed item when source is unavailable")
  func readerCloseFlushSkipsStreamedItemWhenSourceIsUnavailable() async throws {
    let h = PendingHarness(pendingBook, connection: .Offline)
    defer { h.scope.cancel() }
    try await h.explicit().value
    #expect(h.sync.invocations.isEmpty)
    #expect(h.reports.isEmpty)
  }

  @Test("dirty progress for unavailable source waits until source is online")
  func dirtyProgressForUnavailableSourceWaitsUntilSourceIsOnline() async throws {
    let h = PendingHarness(connection: .Offline)
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600()
    #expect(h.sync.invocations.isEmpty)
    #expect(h.reports.isEmpty)
    h.connectivity.markReachable(h.item.sourceType)
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id]])
    #expect(h.reports == [[]])
  }

  @Test("unavailable source exposes queued pending remote sync without reporting failure")
  func unavailableSourceExposesQueuedPendingRemoteSyncWithoutReportingFailure() async throws {
    let h = PendingHarness(connection: .Offline,
      snapshot: .init(sessions: [pendingSession(pendingComic)], entries: [pendingEntry(pendingComic)]))
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600()
    #expect(h.sync.invocations.isEmpty)
    #expect(h.reports.isEmpty)
    let group = try h.singleGroup()
    #expect(group.sourceType == .KAVITA)
    #expect(group.connectivityState == .Offline)
    #expect(group.queuedCount == 2)
    #expect(group.failedCount == 1)
    #expect(Set(group.items.map(\.artifact)) == [.PROGRESS, .JOURNAL_ENTRY, .READING_SESSION])
  }

  @Test("explicit retry probe failure annotates queued pending remote sync")
  func explicitRetryProbeFailureAnnotatesQueuedPendingRemoteSync() async throws {
    let h = PendingHarness(connection: .Offline)
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600()
    try await h.coordinator.recordRemoteSyncAttempt(
      attemptedSourceTypes: [.KAVITA],
      failures: [.init(sourceType: .KAVITA, throwable: RemoteSourceUnavailableException(sourceType: .KAVITA))])
    let attempt = try h.singleGroup().lastAttempt
    #expect(attempt?.errorMessage ==
      "Kavita local network cannot be accessed. Only downloaded or cached items can be opened.")
    #expect(attempt?.attemptedAtEpochMillis != nil)
  }

  @Test("online pending progress failure is reported and annotates sync queue")
  func onlinePendingProgressFailureIsReportedAndAnnotatesSyncQueue() async throws {
    let h = PendingHarness(failure: PendingError())
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    #expect(try h.singleMessage() == "Progress rejected")
    let attempt = try h.singleGroup().lastAttempt
    #expect(attempt?.errorMessage == "Progress rejected")
    #expect(attempt?.attemptedAtEpochMillis != nil)
  }

  @Test("online pending progress failure is not auto retried when marked failed")
  func onlinePendingProgressFailureIsNotAutoRetriedWhenMarkedFailed() async throws {
    let h = PendingHarness(failure: PendingError(), markFailed: true)
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    try await h.advance1600()
    #expect(h.sync.invocations == [[h.item.id]])
    #expect(h.reports.count == 1)
    #expect(h.store.progressByItemIdFlow.value[h.item.id]?.syncState == .FAILED)
    #expect(try h.singleGroup().failedCount == 1)
  }

  @Test("changed automatic observation waits for duplicate throttle before retrying source")
  func changedAutomaticObservationWaitsForDuplicateThrottleBeforeRetryingSource() async throws {
    let h = PendingHarness()
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    h.save(page: 5, at: 456)
    try await h.advance1600()
    #expect(h.sync.invocations == [[h.item.id]])
    h.clock.advance(AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS)
    h.save(page: 6, at: 789)
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id], [h.item.id]])
  }

  @Test("offline failed automatic retry waits for failure backoff after source returns online")
  func offlineFailedAutomaticRetryWaitsForFailureBackoffAfterSourceReturnsOnline() async throws {
    let h = PendingHarness(failure: URLError(.timedOut))
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    try await h.waitForWindow()
    h.connectivity.markReachable(.KAVITA)
    try await h.advance1600()
    #expect(h.sync.invocations == [[h.item.id]])
    h.clock.advance(AUTO_REMOTE_ARTIFACT_FLUSH_FAILURE_BACKOFF_MILLIS)
    h.connectivity.markChecking(.KAVITA)
    try await h.advance1600()
    h.connectivity.markReachable(h.item.sourceType)
    try await h.advance1600(push: true)
    #expect(h.sync.invocations == [[h.item.id], [h.item.id]])
  }

  @Test("explicit flush bypasses automatic failure backoff")
  func explicitFlushBypassesAutomaticFailureBackoff() async throws {
    let h = PendingHarness(failure: PendingError())
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    try await h.explicit().value
    #expect(h.sync.invocations == [[h.item.id], [h.item.id]])
  }

  @Test("non-network pending progress failure does not mark source unavailable")
  func nonNetworkPendingProgressFailureDoesNotMarkSourceUnavailable() async throws {
    let h = PendingHarness(failure: PendingError())
    defer { h.scope.cancel() }
    try await h.explicit().value
    #expect(h.connectivity.reachabilityFor(.KAVITA) == .Online)
    #expect(try h.singleMessage() == "Progress rejected")
  }

  @Test("journal push is skipped for source with pending progress failure")
  func journalPushIsSkippedForSourceWithPendingProgressFailure() async throws {
    let h = PendingHarness(failure: PendingError(), blocksJournal: true)
    defer { h.scope.cancel() }
    try await h.explicit().value
    #expect(h.journalPusher.calls.withLock { $0.isEmpty })
    #expect(try h.singleMessage() == "Progress rejected")
  }

  @Test("journal push failure is reported so pending auto flush can retry")
  func journalPushFailureIsReportedSoPendingAutoFlushCanRetry() async throws {
    let h = PendingHarness(journalFailure: PendingError("Journal rejected"))
    defer { h.scope.cancel() }
    try await h.explicit().value
    let call = try persistenceSingle(h.journalPusher.calls.withLock { $0 })
    #expect(call.0 == .KAVITA)
    #expect(call.1 == [h.item.id])
    #expect(try h.singleMessage() == "Journal rejected")
  }

  @Test("downloaded item reachability failure is queued without reporting sync notice")
  func downloadedItemReachabilityFailureIsQueuedWithoutReportingSyncNotice() async throws {
    let h = PendingHarness(stored: true, failure: URLError(.timedOut))
    defer { h.scope.cancel() }
    try await h.explicit().value
    #expect(h.connectivity.reachabilityFor(.KAVITA) == .Offline)
    #expect(h.reports == [[]])
  }

  @Test("mixed catalog suppresses downloaded pending reachability failure using pending items only")
  func mixedCatalogSuppressesDownloadedPendingReachabilityFailureUsingPendingItemsOnly() async throws {
    let clean = pendingComic.copy {
      $0.id = "kavita:item:clean-streamed"
      $0.remoteId = "clean-streamed"
      $0.title = "Clean Streamed Comic"
    }
    let h = PendingHarness(items: [pendingComic, clean], stored: true, failure: URLError(.timedOut))
    defer { h.scope.cancel() }
    try await h.explicit().value
    #expect(h.sync.invocations == [[h.item.id]])
    #expect(h.connectivity.reachabilityFor(.KAVITA) == .Offline)
    #expect(h.reports == [[]])
  }
}
