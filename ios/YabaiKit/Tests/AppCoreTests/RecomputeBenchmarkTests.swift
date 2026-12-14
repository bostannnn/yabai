import CoreModel
import FeatureReaderCore
import Foundation
import Testing
@testable import AppCore
@testable import CoreCommon

@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["YABAI_BENCHMARKS"] == "1"))
struct RecomputeBenchmarkTests {
  @Test func searchKeystroke() async throws {
    let catalog = try LaunchCatalog()
    let sessions = PendingStore()
    sessions.progressByItemIdFlow.set(ModelStringMap(catalog.progress.map { id, summary in
      (id, ReaderProgressSnapshot(itemId: id, locatorType: .PAGE, page: 4,
        updatedAtEpochMillis: summary.lastReadAtEpochMillis))
    }))
    for source in [SourceType.KAVITA, .GRIMMORY] {
      var first: [LaunchSample] = []
      var broad: [LaunchSample] = []
      var samples: [LaunchSample] = []
      for _ in 0..<3 {
        let h = try AppOwnerHarness(saved: .init(topLevel: .Library, selectedSource: source),
                                    sessions: sessions, initialCatalog: catalog)
        defer { h.stop() }
        let owner = h.owner
        #expect(owner.uiState.items.count == 20_000)
        #expect(owner.uiState.selectedSource == source)
        let matches = source == .KAVITA ? 2_000 : 3_000
        #expect(owner.uiState.selectedLibrarySearchQuery.isEmpty)
        let cold = LaunchTimer()
        owner.onLibrarySearchQueryChanged("h")
        first.append(cold.stop())
        #expect(owner.uiState.selectedLibrarySearchQuery == "h")
        #expect(owner.uiState.visibleItems.count == matches)
        try await settle(h)
        owner.onLibrarySearchQueryChanged("")
        try await settle(h)
        #expect(owner.uiState.selectedLibrarySearchQuery.isEmpty)
        let warm = LaunchTimer()
        owner.onLibrarySearchQueryChanged("h")
        broad.append(warm.stop())
        #expect(owner.uiState.selectedLibrarySearchQuery == "h")
        #expect(owner.uiState.visibleItems.count == matches)
        try await settle(h)
        owner.onLibrarySearchQueryChanged("hous")
        // Let the real worker finish before timing the next synchronous publication.
        try await settle(h)
        #expect(owner.uiState.selectedLibrarySearchQuery == "hous")
        let timer = LaunchTimer()
        owner.onLibrarySearchQueryChanged("house")
        samples.append(timer.stop())
        #expect(owner.uiState.selectedLibrarySearchQuery == "house")
        #expect(owner.uiState.visibleItems.isEmpty)
        try await settle(h)
      }
      LaunchSample.check("First h \(source)", first, cpuLimit: .milliseconds(900))
      LaunchSample.check("Warm h \(source)", broad, cpuLimit: .milliseconds(300))
      LaunchSample.check("Search \(source)", samples, cpuLimit: .milliseconds(90))
    }
  }

  private func settle(_ h: AppOwnerHarness) async throws {
    let deadline = ContinuousClock.now + .seconds(90)
    while h.scope.trackedTaskCount > 0 {
      if ContinuousClock.now >= deadline { throw PersistenceTestError.timeout }
      try await Task.sleep(for: .milliseconds(5))
    }
  }

  @Test func pendingPageTurn() async throws {
    let catalog = try LaunchCatalog()
    let book = try #require(catalog.items.last)
    let h = PendingHarness(book, items: catalog.items, connection: .Offline)
    defer { h.scope.cancel() }
    h.state.selectedReaderItem = book
    h.state.selectedItemId = book.id
    var timer: LaunchTimer?
    var samples: [LaunchSample] = []
    // Both callbacks run inline in collect. Exclude combine, debounce and any network wait.
    h.coordinator.onAutomaticFlushDecision = { _ in
      if let timer { samples.append(timer.stop()) }
      timer = nil
    }
    let task = h.coordinator.observeDirtyProgress(
      scope: h.scope, catalogItemsProvider: { catalog.items },
      stateProvider: {
        if timer == nil { timer = LaunchTimer() }
        return h.state
      }, onSyncFailures: { _ in },
      onPendingRemoteSyncSummaryChanged: { [weak h] in h?.summaries.append($0) })
    for turn in 0...3 {
      if turn > 0 { h.save(page: 4 + turn, at: 123 + Int64(turn)) }
      try await h.waitForWindow()
      h.clock.elapsed.update { $0 += 1_600 }
      try await pendingUntil { samples.count > turn }
      let group = try h.singleGroup()
      #expect(group.items.map(\.itemId) == [book.id])
      #expect(group.items.first?.updatedAtEpochMillis == 123 + Int64(turn))
    }
    h.scope.cancel()
    _ = await task.result
    LaunchSample.check("Pending page turn", Array(samples.dropFirst()), cpuLimit: .milliseconds(30))
  }
}
