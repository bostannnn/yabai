import CoreCommon
import CoreModel
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import FeatureDownloads

struct DownloadSchedulingAddedTest {
  @Test func added_keepSchedulesOneRun() async throws {
    let fixture = SchedulerFixture()
    defer {
      fixture.scope.cancel()
      fixture.gate.open()
    }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    let first = fixture.scheduler.workToken(entryId: "entry-1")
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    #expect(first != nil)
    #expect(fixture.scheduler.workToken(entryId: "entry-1") == first)
    try await waitUntil { fixture.started.value }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    #expect(fixture.source.downloadedItemIds == ["book-1"])
    fixture.gate.open()
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.store.entries.first?.status == .Completed)
  }
  @Test func added_waitsForNetworkBeforeRunning() async throws {
    let fixture = SchedulerFixture(available: false)
    defer {
      fixture.scope.cancel()
      fixture.gate.open()
    }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    try await waitUntil { fixture.monitor.observed.value }
    #expect(!fixture.started.value)
    #expect(fixture.source.downloadedItemIds.isEmpty)
    #expect(fixture.store.entries.first?.status == .Queued)
    fixture.monitor.state.set(AppNetworkState(isAvailable: true))
    try await waitUntil { fixture.started.value }
    fixture.gate.open()
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.store.entries.first?.status == .Completed)
  }
  @Test func added_cancelDuringRunSettlesCanceled() async throws {
    let fixture = SchedulerFixture()
    defer {
      fixture.scope.cancel()
      fixture.gate.open()
    }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    try await waitUntil { fixture.started.value }
    try await controller(fixture.store, fixture.source, fixture.scheduler).cancel(
      entryId: "entry-1")
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.store.entries.first?.status == .Canceled)
    #expect(fixture.store.entries.first?.errorMessage == nil)
  }
  @Test func added_directSchedulerCancelSettlesCanceled() async throws {
    let fixture = SchedulerFixture()
    defer {
      fixture.scope.cancel()
      fixture.gate.open()
    }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    try await waitUntil { fixture.started.value }
    fixture.scheduler.cancelEntry(entryId: "entry-1")
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.store.entries.first?.status == .Canceled)
  }
  @Test func added_rescheduleAfterFinishedTaskRunsAgain() async throws {
    let fixture = SchedulerFixture()
    defer {
      fixture.scope.cancel()
      fixture.gate.open()
    }
    fixture.gate.open()
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.store.entries.first?.status == .Completed)
    try await fixture.store.putEntry(entry: testEntry())
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.source.downloadedItemIds == ["book-1", "book-1"])
  }
  @Test func added_olderTaskEndDoesNotRemoveNewerWork() async throws {
    let fixture = SchedulerFixture()
    defer {
      fixture.scope.cancel()
      fixture.gate.open()
    }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    let oldToken = try #require(fixture.scheduler.workToken(entryId: "entry-1"))
    try await waitUntil { fixture.started.value }
    fixture.gate.open()
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    fixture.monitor.state.set(AppNetworkState(isAvailable: false))
    try await fixture.store.putEntry(entry: testEntry())
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    let newToken = try #require(fixture.scheduler.workToken(entryId: "entry-1"))
    #expect(oldToken != newToken)
    // Reproduce a late cleanup from the old generation after the replacement is registered.
    fixture.scheduler.finish(entryId: "entry-1", token: oldToken)
    #expect(fixture.scheduler.workToken(entryId: "entry-1") == newToken)
    fixture.scheduler.cancelEntry(entryId: "entry-1")
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
  }
  @Test func added_scopeStopQueuesWithoutInProcessRetry() async throws {
    let fixture = SchedulerFixture()
    defer {
      fixture.scope.cancel()
      fixture.gate.open()
    }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    try await waitUntil { fixture.started.value }
    fixture.scope.cancel()
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.store.entries.first?.status == .Queued)
    #expect(fixture.source.downloadedItemIds == ["book-1"])
  }
  @Test func added_cancelWhileWaitingForNetwork() async throws {
    let fixture = SchedulerFixture(available: false)
    defer { fixture.scope.cancel() }
    fixture.scheduler.scheduleEntry(entryId: "entry-1")
    try await waitUntil { fixture.monitor.observed.value }
    fixture.scheduler.cancelEntry(entryId: "entry-1")
    try await waitUntil { fixture.scheduler.workToken(entryId: "entry-1") == nil }
    #expect(fixture.store.entries.first?.status == .Canceled)
    #expect(fixture.source.downloadedItemIds.isEmpty)
  }
}
final class TestNetworkMonitor: AppNetworkConnectivityMonitor {
  let state: CurrentValueFlow<AppNetworkState>
  let observed = CurrentValueFlow(false)
  init(_ available: Bool) { state = CurrentValueFlow(AppNetworkState(isAvailable: available)) }
  var networkStateFlow: ModelFlow<AppNetworkState> {
    observed.set(true)
    return state.flow
  }
}
struct SchedulerFixture: Sendable {
  let scope = TaskScope(), gate = TestGate(), started = CurrentValueFlow(false)
  let monitor: TestNetworkMonitor
  let store = InMemoryDownloadQueueStore(initialEntries: [testEntry()])
  let source: TestRemoteItemDownloadDataSource
  let scheduler: TaskDownloadWorkScheduler
  init(available: Bool = true) {
    monitor = TestNetworkMonitor(available)
    let started = self.started
    let gate = self.gate
    source = TestRemoteItemDownloadDataSource { _ in
      started.set(true)
      try await gate.wait()
    }
    scheduler = TaskDownloadWorkScheduler(
      scope: scope, runner: runner(store, source), monitor: monitor)
  }
}
