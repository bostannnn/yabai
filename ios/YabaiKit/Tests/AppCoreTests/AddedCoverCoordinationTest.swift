@testable import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation
import Synchronization
import Testing

private final class ConcurrentCoverRequests: Sendable {
  private struct State {
    var running = 0
    var peak = 0
  }
  private let state = Mutex(State())
  let release = ReaderTestGate()
  var peak: Int { state.withLock { $0.peak } }

  func fetch(_ variant: LibraryCoverImageVariant) async throws -> URL? {
    state.withLock {
      $0.running += 1
      $0.peak = max($0.peak, $0.running)
    }
    defer { state.withLock { $0.running -= 1 } }
    try await release.wait()
    return coverFile
  }

  func waitForFour() async throws {
    let deadline = ContinuousClock.now + .seconds(5)
    while peak < 4 && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(1)) }
    release.open()
    #expect(peak == 4)
  }
}

struct AddedCoverCoordinationTest {
  @Test @MainActor func finding2BatchRefreshRemovesOnlyOneSourceAndPreservesPendingVariants() {
    let registry = VisibleLibraryCoverRegistry()
    let controller = RemoteCoverController(coverDataSources: [:], coverAccess: [:],
      visibleLibraryCoverRegistry: registry, applicationScope: TaskScope())
    let items = (0..<400).map { coverItem("issue:\($0)", source: $0 % 4 == 0 ? .GRIMMORY : .KAVITA) }
    controller.onLibraryViewportScrollingChanged(isScrolling: true)
    for item in items {
      _ = controller.coverImageUrlFor(item: item, variant: .Grid)
      registry.promoteResolvedUriImmediately(itemId: item.id, variant: .Grid, uri: "grid-\(item.id)")
      registry.promoteResolvedUriWhenViewportIdle(itemId: item.id, variant: .Detail,
        uri: "detail-\(item.id)", coverIdentity: "second")
    }
    controller.refreshSourceAfterCatalogSync(sourceType: .KAVITA)
    #expect(controller.coverResetGeneration.value == 1)
    var survivors: [[UInt16]] = []
    registry.removeAll { id in
      survivors.append(id)
      return false
    }
    let expected = items.filter { $0.sourceType == .GRIMMORY }.flatMap { [textKey($0.id), textKey($0.id)] }
    #expect(survivors == expected)
    controller.onLibraryViewportScrollingChanged(isScrolling: false)
    for item in items {
      let kept = item.sourceType == .GRIMMORY
      #expect(registry.resolvedUriFor(itemId: item.id, variant: .Grid) == (kept ? "grid-\(item.id)" : nil))
      #expect(registry.resolvedUriFor(itemId: item.id, variant: .Detail, coverIdentity: "second")
        == (kept ? "detail-\(item.id)" : nil))
    }
    controller.clearSource(sourceType: .GRIMMORY)
    #expect(items.allSatisfy { registry.resolvedUriFor(itemId: $0.id, variant: .Grid) == nil })
  }

  @Test @MainActor func addedVisibleRequestsDeduplicateAndUseFourPermits() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let tracker = ConcurrentCoverRequests()
    let source = TestCoverSource(lookup: { _, _ in nil }, fetch: tracker.fetch)
    let controller = coverController(source, scope)
    for index in 1...12 {
      let item = coverItem("issue:\(index)")
      for _ in 0..<2 {
        controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { _ in Issue.record("Unexpected failure") }
      }
    }
    try await tracker.waitForFour()
    try await drainCoverTasks(scope)
    #expect(tracker.peak == 4)
    #expect(source.requested.withLock { $0.count } == 12)
    #expect(source.warmCalls.withLock { $0 } == 1)
  }

  @Test func addedBulkPreloadUsesFourPermitsAndOrderedProgress() async throws {
    let tracker = ConcurrentCoverRequests()
    let source = TestCoverSource(lookup: { _, _ in nil }, fetch: tracker.fetch)
    let progress = CurrentValueFlow<[Int]>([])
    let items = (1...3).map { coverItem("issue:\($0)") }
    async let result = testPreloader(source).preload(sourceType: .KAVITA, items: items) { value in
      progress.update { $0.append(value.processedCount) }
    }
    try await tracker.waitForFour()
    let completed = try await result
    #expect(completed.succeededCount == 15)
    #expect(tracker.peak == 4)
    #expect(progress.value == Array(0...15))
  }

  @Test @MainActor func addedOfflineHidesFallbackAndRefreshVersionsOnlyValidHttpUrls() {
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.KAVITA)
    let scope = TaskScope()
    let controller = RemoteCoverController(coverDataSources: [.KAVITA: TestCoverSource(fallback: true)],
      coverAccess: [.KAVITA: TestCoverAccess()], remoteSourceConnectivityPolicy: policy,
      visibleLibraryCoverRegistry: VisibleLibraryCoverRegistry(), applicationScope: scope)
    let item = coverItem("chapter:7", "https://server.example/covers%2F7?q=1#small")
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == item.coverUrl)
    policy.markUnavailable(.KAVITA)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == nil)
    policy.markReachable(.KAVITA)
    controller.refreshSourceAfterCatalogSync(sourceType: .KAVITA)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == "https://server.example/covers/7?q=1#small&coverv=1")
    for url in ["https://server.example/a b", "file:///tmp/cover.jpg", "https://server.example/a[x]"] {
      #expect(controller.coverImageUrlFor(item: coverItem(url, url), variant: .Grid) == url)
    }
  }

  @Test @MainActor func addedRemoveMissingItemsAndSuppressRepeatedSourceErrorUntilClear() async throws {
    let scope = TaskScope()
    let source = TestCoverSource(fallback: true, fetch: { _ in
      throw NSError(domain: "cover", code: 1, userInfo: [NSLocalizedDescriptionKey: "boom"])
    })
    let controller = coverController(source, scope)
    var errors: [String] = []
    let item = coverItem("issue:1", "https://server.example/cover")
    for index in 0...2 {
      if index == 2 { controller.clearSource(sourceType: .KAVITA) }
      controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { errors.append($0) }
      try await drainCoverTasks(scope)
    }
    #expect(errors == Array(repeating: "Unable to load Kavita covers: boom", count: 2))
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == item.coverUrl)
    controller.removeMissingItems(activeItemIds: [])
    source.cache.withLock { $0 = .init(uri: coverFile, isPersistent: true) }
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
  }
}
