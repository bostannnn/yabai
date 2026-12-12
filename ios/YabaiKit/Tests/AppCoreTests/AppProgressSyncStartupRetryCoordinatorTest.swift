import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Testing

@testable import AppCore

@MainActor struct AppProgressSyncStartupRetryCoordinatorTest {
  @Test func noPushCheckpointDetectsDuplicateWithSeparateStartupPolicy() async throws {
    for _ in 0..<50 {
      let h = PendingHarness(startupComic, isStartup: true, paused: true, separateStartupPolicy: true)
      defer { h.scope.cancel() }
      let startup = h.retry()
      try await pendingUntil { !h.sync.invocations.isEmpty }
      h.observe()
      try await h.advance1600()
      #expect(h.sync.invocations == [[h.item.id], [h.item.id]])
      h.sync.gate.open()
      try await startup.value
    }
  }

  @Test("startup retry pre-record suppresses dirty observer duplicate while flush is in flight")
  func startupRetryPreRecordSuppressesDirtyObserverDuplicateWhileFlushIsInFlight() async throws {
    let h = PendingHarness(startupComic, isStartup: true, paused: true)
    defer { h.scope.cancel() }
    let startup = h.retry()
    try await pendingUntil { !h.sync.invocations.isEmpty }
    #expect(h.sync.invocations == [[h.item.id]])
    h.observe()
    try await h.advance1600()
    #expect(h.sync.invocations == [[h.item.id]])
    h.sync.gate.open()
    try await startup.value
  }

  @Test("startup retry skips pending source already recorded by automatic policy")
  func startupRetrySkipsPendingSourceAlreadyRecordedByAutomaticPolicy() async throws {
    let h = PendingHarness(startupComic, isStartup: true, paused: true)
    defer { h.scope.cancel() }
    h.policy.recordAutomaticFlushAttempt(
      pendingKeys: pendingRemoteArtifactAutoFlushKeys(
        progressByItemId: h.store.progressByItemIdFlow.value, journalSnapshot: .init()),
      attemptedItems: [h.item], failures: [])
    let task = h.retry()
    try await pendingUntil { !h.reports.isEmpty || !h.sync.invocations.isEmpty }
    #expect(h.sync.invocations.isEmpty)
    h.sync.gate.open()
    try await task.value
  }
}
