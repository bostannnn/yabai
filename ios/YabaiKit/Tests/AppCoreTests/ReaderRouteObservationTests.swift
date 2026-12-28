import CoreModel
import Observation
import Synchronization
import Testing
@testable import AppCore

@MainActor struct ReaderRouteObservationTests {
  @Test func progressStillPublishesAndRouteFollowsSelectionAndExit() throws {
    let harness = try AppOwnerHarness()
    defer { harness.stop() }
    let publication = try AppStatePublication(factory: harness.initial, scope: harness.scope)
    let first = akiraIssue(1)
    let second = akiraIssue(2)
    var ui = AppUiState(selectedItemId: first.id, activeReader: first.format, items: [first, second])
    publication.publish(ui)
    let route = Mutex(false)
    let progress = Mutex(false)
    withObservationTracking {
      _ = publication.routeState.selectedItem
    } onChange: { route.withLock { $0 = true } }
    withObservationTracking {
      _ = publication.uiState.progressByItemId
    } onChange: { progress.withLock { $0 = true } }
    ui.progressByItemId[first.id] = .init(label: "30%", fraction: 0.3)
    publication.publish(ui)
    ui.journalSnapshot.monthStats.pagesRead += 1
    publication.publish(ui)
    ui.pendingRemoteSyncSummary.groups = [.init(sourceType: .KAVITA, connectivityState: .Offline, items: [])]
    publication.publish(ui)
    #expect(progress.withLock { $0 })
    #expect(!route.withLock { $0 })
    #expect(publication.uiState == ui)
    #expect(publication.states.value == ui)
    #expect(publication.routeState == ui)
    ui.selectedItemId = second.id
    publication.publish(ui)
    #expect(route.withLock { $0 })
    #expect(publication.routeState.selectedItem == second)
    let closed = Mutex(false)
    withObservationTracking {
      _ = publication.routeState.activeReader
    } onChange: { closed.withLock { $0 = true } }
    ui.activeReader = nil
    publication.publish(ui)
    #expect(closed.withLock { $0 })
  }

  /// SwiftUI can draw from inside the notice. What it finds there must be the new value: it doesn't always come back.
  @Test func theNoticeComesAfterTheValue() throws {
    let harness = try AppOwnerHarness()
    defer { harness.stop() }
    let publication = try AppStatePublication(factory: harness.initial, scope: harness.scope)
    let found = Mutex<SourceType?>(nil)
    withObservationTracking {
      _ = publication.routeState
    } onChange: {
      MainActor.assumeIsolated {
        let source = publication.routeState.selectedSource
        found.withLock { $0 = source }
      }
    }
    var ui = publication.uiState
    ui.selectedSource = ui.selectedSource == .KAVITA ? .GRIMMORY : .KAVITA
    publication.publish(ui)
    #expect(found.withLock { $0 } == ui.selectedSource)
    #expect(publication.states.value == ui)
  }
}
