import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import AppCore
@testable import CoreCommon
@testable import YabaiUI

@MainActor struct AppOwnerRecoveryAddedTest {
  @Test func addedNetworkReturnImmediatelyAfterStartRetriesOfflineSource() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.probe.budget.set(false)
    h.policy.markUnavailable(.KAVITA)
    try h.owner.start()
    #expect(h.owner.uiState.selectedSourceConnectivity == .Offline)
    h.network.current.set(.init(isAvailable: true, defaultNetworkId: 7))
    try await libraryWait { h.probe.calls.value == 1 }
    h.probe.gate.open()
    try await libraryWait { h.owner.uiState.selectedSourceConnectivity == .Online }
    #expect(h.owner.uiState.progressSyncNotice == nil)
  }

  @Test func addedStartupErrorUsesSourceNameAndExplicitRetryRegistersImmediately() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.probe.failure.set(.userAuthenticationRequired)
    try h.owner.start()
    h.probe.gate.open()
    try await libraryWait { h.owner.uiState.connection(.KAVITA).isError }
    #expect(h.owner.uiState.connection(.KAVITA).message == "Unable to check Kavita: Probe interrupted")
    #expect(!h.owner.uiState.connection(.GRIMMORY).isError)
    h.probe.gate.opened.set(false)
    h.probe.failure.set(nil)
    h.owner.retrySelectedSourceConnection()
    #expect(h.policy.reachabilityFor(.KAVITA) == .Checking)
    h.probe.gate.open()
    try await libraryWait { h.probe.calls.value == 2 && h.owner.uiState.selectedSourceConnectivity == .Online }
  }

  @Test func addedCancelledProbeDoesNotPublishAnErrorOrToast() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.probe.failure.set(.cancelled)
    h.probe.gate.open()
    h.owner.retrySelectedSourceConnection()
    #expect(h.policy.reachabilityFor(.KAVITA) == .Checking)
    try await drainReaderScope(h.scope)
    #expect(h.probe.calls.value == 1)
    try h.owner.start()
    try await libraryWait { h.probe.calls.value == 2 }
    h.owner.onCleared()
    try await drainReaderScope(h.scope)
    #expect(h.owner.toasts.current == nil)
    #expect(!h.owner.uiState.connection(.KAVITA).isError)
    #expect(h.owner.uiState.progressSyncNotice == nil)
  }

  @Test func addedInvalidProgressDuringImportKeepsPublishedSelectionAndThrows() async throws {
    let h = try AppOwnerHarness()
    defer { h.stop() }
    h.owner.onTopLevelSelected(.Settings)
    let before = h.owner.uiState
    let route = h.route.restore()
    h.sessions.progressByItemIdFlow.set([
      grimmoryBook.id: .init(itemId: grimmoryBook.id, locatorType: .PERCENT, percent: .nan)
    ])
    await #expect(throws: LibraryProgressError.invalidPercentage) {
      try await h.owner.importDocument(URL(fileURLWithPath: "/imports/akira.cbz"))
    }
    #expect(h.owner.uiState == before)
    #expect(h.route.restore() == route)
    #expect(h.owner.toasts.current == nil)
  }
}
