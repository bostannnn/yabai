@testable import AppCore
import CoreDatabase
import CoreModel
import FeatureReaderCore
import Testing
@testable import CoreCommon
@testable import DataRepository
@testable import YabaiUI

@MainActor struct AppStateOwnerRound1Test {
  @Test func finding1PersistedMarkSurvivesImmediateClear() async throws {
    let reader = try ReaderPersistenceHarness()
    let h = try AppOwnerHarness(sessions: reader.store)
    defer { h.stop(); reader.scope.cancel() }
    let item = akiraIssue(1)
    try h.owner.start()
    h.owner.onSetReadStatus(item, markAsRead: true)
    let snapshot = reader.store.getProgress(item: item)
    h.owner.onCleared()
    try await drainReaderScope(h.scope)
    try await reader.drain()
    #expect(snapshot?.isFinished == true)
    #expect(snapshot?.syncState == .DIRTY)
    #expect(h.journal.attempts.value == 0)
    #expect(h.owner.toasts.current == nil)
    let row = try persistenceSingle(await reader.progress.dao.getAll())
    #expect(row.itemId == item.id)
    #expect(row.toSnapshot() == snapshot)
  }

  @Test func finding1MarkThenUndoAlwaysEndsExplicitlyUnread() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let item = akiraIssue(1)
    var missingPrefix = 0
    var reversed = 0
    for _ in 0..<80 {
      h.owner.onSetReadStatus(item, markAsRead: true)
      let marked = h.sessions.getProgress(item: item)
      h.owner.onSetReadStatus(item, markAsRead: false)
      let undone = h.sessions.getProgress(item: item)
      if marked?.isFinished != true || undone?.isExplicitUnreadReset != true { missingPrefix += 1 }
      try await drainReaderScope(h.scope)
      let final = h.sessions.getProgress(item: item)
      if final?.isFinished != false || final?.isExplicitUnreadReset != true || final?.syncState != .DIRTY {
        reversed += 1
      }
    }
    #expect(missingPrefix == 0)
    #expect(reversed == 0)
  }

  private func offlineWithoutSession() throws -> AppOwnerHarness {
    let h = try AppOwnerHarness()
    h.probe.session.set(nil)
    h.policy.markUnavailable(.KAVITA)
    #expect(h.owner.uiState.selectedSource == .KAVITA)
    #expect(h.owner.uiState.items.contains(akiraIssue(1)))
    return h
  }

  @Test func finding2NoSessionRetryClearsPolicyBeforeReturn() async throws {
    let h = try offlineWithoutSession()
    defer { h.stop() }
    h.probe.budget.set(false)
    try h.owner.start()
    #expect(!h.owner.uiState.connection(.KAVITA).hasStoredSession)
    #expect(h.policy.reachabilityFor(.KAVITA) == .Offline)
    h.owner.retrySelectedSourceConnection()
    #expect(h.policy.reachabilityFor(.KAVITA) == .Unknown)
    try await libraryWait { h.owner.uiState.selectedSourceConnectivity == .Unknown }
  }

  @Test func finding2NoSessionAndClearCannotLeaveRetryChecking() async throws {
    let h = try offlineWithoutSession()
    defer { h.stop() }
    h.owner.retrySelectedSourceConnection()
    let onReturn = h.policy.reachabilityFor(.KAVITA)
    h.owner.onCleared()
    try await drainReaderScope(h.scope)
    #expect(onReturn == .Unknown)
    #expect(h.policy.reachabilityFor(.KAVITA) == .Unknown)
  }

  @Test func finding2NoSessionStartupClearsPolicyBeforeReturn() throws {
    let h = try offlineWithoutSession()
    defer { h.stop() }
    try h.owner.start()
    #expect(h.events.value.first == "probe")
    #expect(h.policy.reachabilityFor(.KAVITA) == .Unknown)
    #expect(h.owner.uiState.selectedSourceConnectivity == .Unknown)
  }

  @Test func finding2NoSessionStartupNeedsNoBackgroundWorkToClearPolicy() throws {
    let h = try offlineWithoutSession()
    defer { h.stop() }
    let checks = RemoteSourceConnectivityStartupCoordinator(
      healthChecks: [h.probe], remoteSourceConnectivityPolicy: h.policy)
    _ = try checks.beginConfiguredChecks()
    #expect(h.policy.reachabilityFor(.KAVITA) == .Unknown)
  }

  @Test func finding3CoverResetGenerationIsReadOnlyAndTracksRealResets() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    let generation = h.owner.coverResetGeneration
    #expect((generation as Any) as? CurrentValueFlow<Int64> == nil)
    var updates = generation.makeAsyncIterator()
    #expect(generation.value == 0)
    #expect(try await updates.next() == 0)
    h.owner.clearCachedCovers(.KAVITA)
    #expect(generation.value == 1)
    try await drainReaderScope(h.scope)
    #expect(generation.value == 2)
    #expect(try await updates.next() == 2)
  }

  @Test func finding4HostCanReleaseListsWhileLibraryOwnerRemainsLive() throws {
    let app: AppViewModel
    weak var lists: AppListsViewModel?
    do {
      let host = try AppOwnerHarness()
      app = host.owner
      lists = host.lists.model
      host.lists.stop()
      host.application.cancel()
    }
    defer { app.onCleared() }
    #expect(lists == nil)
    app.openLibrarySource(.GRIMMORY)
    #expect(app.uiState.selectedSource == .GRIMMORY)
  }
}
