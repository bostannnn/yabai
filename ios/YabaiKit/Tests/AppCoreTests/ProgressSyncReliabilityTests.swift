import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import AppCore

struct ProgressSyncReliabilityTests {
  @Test func simultaneousFlushesSendTheSamePositionOnlyOnce() async throws {
    let store = PendingStore()
    let item = pendingComic
    store.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: 5), syncState: .DIRTY,
      updatedAtEpochMillis: 100)
    let sent = Mutex(0)
    let started = ReaderTestGate()
    let secondPlanned = ReaderTestGate()
    let first = Task {
      try await pushDirtyProgress(readerSessionStore: store) { _ in
        .push(push: {
          sent.withLock { $0 += 1 }
          started.open()
          try await secondPlanned.wait()
          return .pushed
        })
      }
    }
    try await started.wait()
    let failures = try await pushDirtyProgress(readerSessionStore: store) { _ in
      secondPlanned.open()
      return .push(push: {
        sent.withLock { $0 += 1 }
        return .pushed
      })
    }
    #expect(try await first.value.isEmpty)
    #expect(failures.isEmpty)
    #expect(sent.withLock { $0 } == 1)
    #expect(store.getProgress(item: item)?.syncState == .CLEAN)
  }

  @Test func laterItemChangedDuringBatchDoesNotUploadAnObsoletePage() async throws {
    let store = PendingStore()
    for (time, item) in [pendingComic, startupComic].enumerated() {
      store.saveProgress(
        item: item, locator: .init(locatorType: .PAGE, page: 1), syncState: .DIRTY,
        updatedAtEpochMillis: Int64(time))
    }
    let sent = Mutex<[String]>([])
    _ = try await pushDirtyProgress(readerSessionStore: store) { row in
      .push(push: {
        sent.withLock { $0.append(row.itemId) }
        if row.itemId == pendingComic.id {
          store.saveProgress(
            item: startupComic, locator: .init(locatorType: .PAGE, page: 6),
            syncState: .DIRTY, updatedAtEpochMillis: 3)
        }
        return .pushed
      })
    }
    #expect(sent.withLock { $0 } == [pendingComic.id])
    #expect(store.getProgress(item: startupComic)?.page == 6)
    #expect(store.getProgress(item: startupComic)?.syncState == .DIRTY)
  }

  @Test func stalePullCannotReplaceNewSaveOrClearSettledUploadOnDisk() async throws {
    let h = try ReaderPersistenceHarness()
    defer { h.scope.cancel() }
    let item = persistenceItem()
    let adapter = ReaderSessionProgressStoreAdapter(readerSessionStore: h.store)
    let initial = adapter.forRemotePull()
    h.store.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: 5), syncState: .DIRTY,
      pageCount: 10, updatedAtEpochMillis: 1_000)
    initial.saveProgress(
      item: item, locator: .init(locatorType: .PAGE, page: 3), syncState: .CLEAN,
      pageCount: 8, updatedAtEpochMillis: 900_000)
    #expect(h.store.getSession(item: item)?.pageCount == 10)
    let beforeUpload = adapter.forRemotePull()
    _ = try await pushDirtyProgress(readerSessionStore: h.store) { _ in .push(push: { .pushed }) }
    beforeUpload.clearProgress(itemId: item.id)
    try await h.store.flushPendingWrites()
    let row = try persistenceSingle(await h.progress.dao.getAll()).toSnapshot()
    #expect(row == h.store.getProgress(item: item))
    #expect(row.page == 5)
    #expect(row.syncState == .CLEAN)
    adapter.forRemotePull().clearProgress(itemId: item.id)
    try await h.store.flushPendingWrites()
    #expect(try await h.progress.dao.getAll().isEmpty)
  }

  @Test func completedUnreadResetInvalidatesOlderPullThatStartedEmpty() async throws {
    let h = try ReaderPersistenceHarness()
    defer { h.scope.cancel() }
    let item = persistenceItem()
    let adapter = ReaderSessionProgressStoreAdapter(readerSessionStore: h.store)
    try await h.store.hydrate()
    let first = adapter.forRemotePull()
    let second = adapter.forRemotePull()
    h.store.saveProgress(
      item: item, locator: .init(locatorType: .PERCENT, percent: 0),
      isExplicitUnreadReset: true, syncState: .DIRTY, updatedAtEpochMillis: 100)
    _ = try await pushDirtyProgress(readerSessionStore: h.store) { _ in .push(push: { .pushed }) }
    try #require(h.store.getProgress(item: item) == nil)
    for pull in [first, second] {
      pull.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 7), pageCount: 20)
    }
    try await h.store.flushPendingWrites()
    #expect(h.store.getProgress(item: item) == nil)
    #expect(h.store.getSession(item: item) == nil)
    #expect(try await h.progress.dao.getAll().isEmpty)

    let other = persistenceItem("other")
    first.saveProgress(item: other, locator: .init(locatorType: .PAGE, page: 3))
    adapter.forRemotePull().saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 8))
    try await h.store.flushPendingWrites()
    #expect(try await h.progress.dao.getByItemId(itemId: other.id)?.page == 3)
    #expect(try await h.progress.dao.getByItemId(itemId: item.id)?.page == 8)
  }

  @Test func hydrationCannotResurrectAnUploadedUnreadReset() async throws {
    let h = try ReaderPersistenceHarness()
    defer { h.scope.cancel() }
    let item = persistenceItem()
    h.store.saveProgress(
      item: item, locator: .init(locatorType: .PERCENT, percent: 0),
      isExplicitUnreadReset: true, syncState: .DIRTY, pageCount: 10, updatedAtEpochMillis: 100)
    try await h.store.flushPendingWrites()
    let started = ReaderTestGate()
    let release = ReaderTestGate()
    defer { release.open() }
    let deletion = h.startup.calls.withLock { $0 + 1 }
    h.startup.action.withLock { action in
      action = { count in
        if count == deletion {
          started.open()
          try? await release.wait()
        }
      }
    }
    let upload = Task {
      try await pushDirtyProgress(readerSessionStore: h.store) { _ in .push(push: { .pushed }) }
    }
    try await started.wait()
    try await h.store.hydrate()
    release.open()
    _ = try await upload.value
    #expect(h.store.getProgress(item: item) == nil)
    #expect(h.store.getSession(item: item)?.pageCount == 10)
    #expect(try await h.progress.dao.getAll().isEmpty)
    h.store.saveProgress(item: item, locator: .init(locatorType: .PAGE, page: 2), syncState: .DIRTY)
    try await h.store.flushPendingWrites()
    #expect(try persistenceSingle(await h.progress.dao.getAll()).page == 2)
  }

  @MainActor @Test func reconnectInsideBackoffRetriesWithoutAnotherNetworkChange() async throws {
    let h = PendingHarness(failure: URLError(.timedOut))
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    try await h.waitForWindow()
    h.connectivity.markReachable(h.item.sourceType)
    try await h.advance1600()
    try await pendingUntil { !h.clock.retryDelays.value.isEmpty }
    #expect(h.clock.retryDelays.value == [60_000])
    #expect(h.sync.invocations.count == 1)
    h.clock.advance(60_000)
    h.clock.elapsed.update { $0 += 60_000 }
    try await pendingUntil { h.reports.count == 2 }
    #expect(h.sync.invocations.count == 2)
    #expect(h.connectivity.isUnavailable(h.item.sourceType))
    try await h.advance1600()
    #expect(h.clock.retryDelays.value == [60_000])
  }

  @MainActor @Test func editDuringStartupIsSentAtThrottleBoundaryWithoutAnotherEdit() async throws {
    let h = PendingHarness(isStartup: true, paused: true)
    defer { h.scope.cancel() }
    let startup = h.startup.retryAfterHydration(
      scope: h.scope, onSyncFailures: { _ in },
      onSyncAttempt: { sources, failures, items in
        try await h.coordinator.recordRemoteSyncAttempt(
          attemptedSourceTypes: sources, failures: failures, attemptedItems: items)
      })
    try await pendingUntil { h.sync.invocations.count == 1 }
    h.save(page: 7, at: 456)
    h.sync.gate.open()
    try await startup.value
    h.observe()
    try await h.advance1600()
    try await pendingUntil { !h.clock.retryDelays.value.isEmpty }
    #expect(h.sync.invocations.count == 1)
    #expect(h.clock.retryDelays.value == [15_000])
    h.clock.advance(15_000)
    h.clock.elapsed.update { $0 += 15_000 }
    try await pendingUntil { h.reports.count == 1 }
    #expect(h.sync.invocations.count == 2)
    #expect(try h.singleGroup().items.first?.updatedAtEpochMillis == 456)
  }

  @MainActor @Test func clearingProgressCancelsDeferredUpload() async throws {
    let h = PendingHarness()
    defer { h.scope.cancel() }
    h.observe()
    try await h.advance1600(push: true)
    h.save(page: 6, at: 500)
    try await h.advance1600()
    try await pendingUntil { !h.clock.retryDelays.value.isEmpty }
    h.store.clearProgress(itemId: h.item.id)
    try await h.advance1600()
    h.clock.advance(15_000)
    h.clock.elapsed.update { $0 += 15_000 }
    #expect(h.sync.invocations.count == 1)
    #expect(h.summaries.last?.totalCount == 0)
  }
}
