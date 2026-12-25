import CoreModel
import Foundation
import Testing
@testable import AppCore

// Run with YABAI_BENCHMARKS=1 scripts/kit-test.sh --disable-automatic-resolution --filter LaunchBenchmarkTests --no-parallel
@Suite(.enabled(if: ProcessInfo.processInfo.environment["YABAI_BENCHMARKS"] == "1"))
struct LaunchBenchmarkTests {
  @Test("Cold catalog main actor benchmark") func catalogBenchmark() async throws {
    let catalog = try LaunchCatalog()
    let snapshot = AppCatalogSnapshot(
      libraries: catalog.libraries, catalogItems: catalog.items, items: catalog.items,
      downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [],
      includesRemoteItemLocalState: false, remoteItemLocalStateKnownSourceLibraryScopeIds: [],
      progressByItemId: catalog.progress, hydratedSources: [.KAVITA, .GRIMMORY], themeMode: .system)
    var samples: [LaunchSample] = []
    for _ in 0..<3 {
      // As in observeCatalog, prepare the snapshot on the worker before hopping to the actor.
      let merge = RemoteItemScopeIds.$cache.withValue(.init()) { AppCatalogSnapshotMerge(snapshot) }
      samples.append(try await publish(merge))
    }
    LaunchSample.check("Cold catalog main actor", samples, cpuLimit: .seconds(12))
  }

  @MainActor private func publish(_ merge: AppCatalogSnapshotMerge) async throws -> LaunchSample {
    let harness = try LibraryCatalogHarness([])
    defer { harness.scope.cancel() }
    // Grimmory publishes a quick projection synchronously, including the two-source index.
    let driver = try LibraryStateDriver(AppUiState(selectedSource: .GRIMMORY))
    // The quick publication is synchronous. Stop the deferred worker before it can enter compute.
    driver.scope.cancel()
    let states = CurrentValueFlow(driver.state)
    let items = CurrentValueFlow(driver.state.items)
    var elapsed: LaunchSample?
    let timer = LaunchTimer()
    try harness.coordinator.applyCatalog(merge) { transform in
      do {
        try driver.coordinator.updateState(
          currentState: driver.state, transform: transform, scope: driver.scope
        ) { next in
          driver.publish(next)
          states.set(next)
          items.set(next.items)
          if elapsed == nil { elapsed = timer.stop() }
        }
      } catch { Issue.record(error) }
    }
    try await driver.drain()
    #expect(harness.coordinator.catalogItems().count == 20_000)
    #expect(states.value.visibleItems.count == 3_000)
    #expect(items.value.count == 20_000)
    return try #require(elapsed)
  }
}
