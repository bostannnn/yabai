import CoreModel
import CoreNetwork
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct DownloadLogicAddedTest {
  @Test func added_entryStatesAndSnapshotSignatures() {
    let states = DownloadEntryStatus.allCases.map { state in
      testEntry(state.rawValue, status: state, done: ["book-1"])
    }
    let snapshot = DownloadEntriesSnapshot(entries: states)
    #expect(
      snapshot.activeEntries.map(\.status) == [.Queued, .PausedConnectivity, .Running, .Canceling])
    #expect(snapshot.failedEntries.map(\.status) == [.Failed])
    #expect(snapshot.completedEntries.map(\.status) == [.Completed, .Canceled])
    #expect(Array(snapshot.activeTrackedItemIds) == ["book-1"])
    #expect(
      Array(snapshot.completionSignature)
        == DownloadEntryStatus.allCases.map { "\($0.rawValue):book-1" })
    #expect(
      states.map(\.progressLabel) == [
        "1/1 files", "Waiting for server", "Downloading", "Canceling", "Ready", "1/1 files",
        "1/1 files",
      ])
    #expect(states.filter(\.canCancel).map(\.status) == [.Queued, .PausedConnectivity, .Running])
    #expect(states.filter(\.canRetry).map(\.status) == [.Failed, .Canceled])
    #expect(states.filter(\.canRemove).map(\.status) == [.Failed, .Canceled])
    #expect(states.filter(\.canOpen).map(\.status) == [.Completed])
    let empty = testEntry(items: [])
    #expect(
      DownloadEntriesSnapshot(entries: [empty]).buttonState == DownloadsButtonState(activeCount: 1))
  }
  @Test func added_batchFilteringMixedSourcesAndSchedulingGate() async throws {
    let store = InMemoryDownloadQueueStore()
    let scheduler = RecordingDownloadWorkScheduler()
    let first = testReadableItem("a")
    let second = testReadableItem("b").copy { $0.sourceType = .GRIMMORY }
    let sut = RemoteDownloadQueueController(
      store: store, scheduler: scheduler,
      remoteDownloadDataSources: [
        TestRemoteItemDownloadDataSource(), TestRemoteItemDownloadDataSource(sourceType: .GRIMMORY),
      ])
    #expect(try await sut.enqueueBatch(selectedItems: [], allItems: []).outcome == .NothingSelected)
    let mixed = try await sut.enqueueBatch(
      selectedItems: [first, second], allItems: [first, second])
    #expect(mixed.outcome == .MixedSources)
    #expect(mixed.isError)
    #expect(mixed.message == "Pick books from one source to download them together")
    #expect(store.entries.isEmpty)
    let queued = try await sut.enqueueBatch(
      selectedItems: [first, first], allItems: [first], canScheduleSource: { _ in false })
    #expect(queued.message == "Waiting for Kavita")
    #expect(store.entries.first?.status == .PausedConnectivity)
    #expect(scheduler.scheduledEntryIds.isEmpty)
    #expect(store.entries.first?.actionItemIds == ["a"])
    let cached = controller(
      InMemoryDownloadQueueStore(), TestRemoteItemDownloadDataSource(storedItemIds: ["a"]))
    #expect(try await cached.enqueue(item: first, items: [first]).outcome == .AlreadyAvailable)
  }
  @Test func added_waitingSourcesKeepFirstSeenOrderAndQueuedCancelIsImmediate() async throws {
    let entries = [
      testEntry("a", status: .PausedConnectivity).copy { $0.sourceType = .GRIMMORY }, testEntry("b"),
      testEntry("c"), testEntry("d", status: .Running).copy { $0.sourceType = .GRIMMORY },
    ]
    let store = InMemoryDownloadQueueStore(initialEntries: entries)
    let sut = controller(store)
    #expect(try await Array(sut.waitingSourceTypes()) == [.GRIMMORY, .KAVITA])
    // A server whose only entry is running is not waiting (two servers since Stump left, so a case of its own).
    let runningOnly = controller(
      InMemoryDownloadQueueStore(initialEntries: [
        testEntry("e"), testEntry("f", status: .Running).copy { $0.sourceType = .GRIMMORY },
      ]))
    #expect(try await Array(runningOnly.waitingSourceTypes()) == [.KAVITA])
    try await sut.cancel(entryId: "b")
    #expect(store.entries.first { $0.id == "b" }?.status == .Canceled)
    #expect(store.entries.first { $0.id == "b" }?.completedAtEpochMillis != nil)
  }
  @Test func actionableFailuresReachTheQueueWithoutProviderPaths() async throws {
    let cases: [(any Error, String)] = [
      (POSIXError(.ENOSPC), "Not enough storage. Free up space and retry."),
      (CocoaError(.fileWriteOutOfSpace, userInfo: [NSFilePathErrorKey: "/private/book.pdf"]),
       "Not enough storage. Free up space and retry."),
      (URLError(.badServerResponse),
       "The server didn’t return a complete book. Check the connection and retry."),
      (URLError(.networkConnectionLost), "Download interrupted. Check your connection and retry."),
    ]
    for (error, message) in cases {
      let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
      let source = TestRemoteItemDownloadDataSource { _ in throw error }
      #expect(try await runner(store, source).runEntry(entryId: "entry-1") == .Failure)
      #expect(store.entries.first?.errorMessage == message)
    }
  }

  @Test func added_workerFailureMessages() async throws {
    let errors: [any Error] = [
      DownloadError("Exact failure."),
      NSError(domain: "Test", code: 1, userInfo: [NSLocalizedDescriptionKey: "NSError message"]),
      NSError(domain: "Test", code: 1, userInfo: [NSLocalizedDescriptionKey: " \n"]),
      OpaqueDownloadError(),
    ]
    for (error, expected) in zip(
      errors, ["Exact failure.", "NSError message", "Unknown error", "Unknown error"])
    {
      let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
      let source = TestRemoteItemDownloadDataSource { _ in throw error }
      #expect(try await runner(store, source).runEntry(entryId: "entry-1") == .Failure)
      #expect(store.entries.first?.status == .Failed)
      #expect(store.entries.first?.errorMessage == expected)
    }
    let missing = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    let sut = RemoteDownloadWorkerRunner(
      store: missing, remoteDownloadDataSources: [], completionSideEffects: [])
    #expect(try await sut.runEntry(entryId: "entry-1") == .Failure)
    #expect(missing.entries.first?.errorMessage == "Offline download is not supported for book-1.")
    let empty = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    #expect(try await runner(empty, EmptyDownloadSource()).runEntry(entryId: "entry-1") == .Failure)
    #expect(empty.entries.first?.errorMessage == "Unable to download book-1.")
  }
  @Test func added_urlSessionCancellationDoesNotRecordFailure() async throws {
    let started = CurrentValueFlow(false)
    let source = TestRemoteItemDownloadDataSource { _ in
      started.set(true)
      do { try await Task.sleep(for: .seconds(60)) } catch { throw URLError(.cancelled) }
    }
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
    let task = Task { try await runner(store, source).runEntry(entryId: "entry-1") }
    try await waitUntil { started.value }
    task.cancel()
    #expect(try await task.value == .Stopped)
    #expect(store.entries.first?.status == .Queued)
    #expect(store.entries.first?.errorMessage == nil)
  }
  /// The queue says a moment after the transfer that a file is saved. The rings must not fall back in between.
  @Test @MainActor func added_theRingsNeverFallBackBetweenTheFilesOfABatch() async throws {
    let id = "ring-entry"
    let row = Mutex<[Double]>([])
    let button = Mutex<[Double]>([])
    // The store asks for the entry before each write, so this looks while a file is received but not yet saved.
    let store = InMemoryDownloadQueueStore(initialEntries: [testEntry(id, items: ["a", "b", "c"])]) { _, _, store in
      guard let entry = store.entries.first, entry.status == .Running else { return }
      let sample = await LiveTransfers.shared.current[id]
      let live = await DownloadEntriesSnapshot(entries: [entry]).liveButtonState.progress
      row.withLock { $0.append(entry.fileProgressFraction(sample: sample) ?? 0) }
      button.withLock { $0.append(Double(live ?? 0)) }
    }
    let source = TestRemoteItemDownloadDataSource { _ in
      let report = try #require(BodyProgress.report)
      for received in [40, 100] as [Int64] {
        await report(received, 100)
        _ = try await store.getEntry(entryId: id)
      }
    }
    #expect(try await runner(store, source).runEntry(entryId: id) == .Success)
    for seen in [row.withLock { $0 }, button.withLock { $0 }] {
      #expect(seen.contains { abs($0 - 0.8) < 0.001 } && seen.last == 1)
      #expect(seen == seen.sorted(), "\(seen)")
    }
    #expect(LiveTransfers.shared.current[id] == nil)
  }
  @Test func added_sheetClampsProgressAndUsesCalendarDaysAcrossDST() throws {
    let entry = testEntry(status: .Failed, items: ["a", "b"], done: ["a", "b", "extra"]).copy {
      $0.errorMessage = "  HTTP 500.\n"
    }
    #expect(entry.fileProgressFraction() == 1)
    #expect(entry.fileProgressLabel() == "2 of 2 files")
    #expect(entry.failureLabel() == "Got 2 of 2 files. HTTP 500")
    let zone = try #require(TimeZone(identifier: "America/New_York"))
    let now = at(2026, 3, 9, 0, 30, zone: zone)
    let yesterday = at(2026, 3, 8, 0, 15, zone: zone)
    #expect(
      downloadFinishedTimeLabel(epochMillis: yesterday, nowEpochMillis: now, zone: zone) == "00:15")
    let days = finishedDownloadsByDay(
      entries: [testEntry(status: .Completed, completedAt: yesterday)], nowEpochMillis: now,
      zone: zone)
    #expect(days.map(\.label) == ["Yesterday"])
  }
  @Test func added_displayFallsBackToQueuedMetadataAndRejectsBadFormat() throws {
    let entry = testEntry(items: ["a", "b"], done: ["b"]).copy {
      $0.actionItems[1].comicSeries = "Series"
      $0.actionItems[1].comicIssueTitle = "Issue"
      $0.actionItems[1].coverUrl = "cover"
    }
    let display = try entry.displayItemForDownloads { _ in nil }
    #expect(display?.id == "b")
    #expect(display?.comicMetadata?.series == "Series")
    #expect(display?.coverUrl == "cover")
    #expect(try testEntry(items: []).displayItemForDownloads { _ in nil } == nil)
  }
}
private struct OpaqueDownloadError: Error {}
private struct EmptyDownloadSource: RemoteItemDownloadDataSource {
  let sourceType = SourceType.KAVITA
  func storedDocumentUri(item: ReadableItem) -> URL? { nil }
  func downloadToLocalStorage(item: ReadableItem) async throws -> URL? { nil }
  func storedDocumentItemIds(items: [ReadableItem]) async throws -> ModelStringSet { [] }
  func deleteStoredDocument(item: ReadableItem) async throws -> Bool { false }
}
