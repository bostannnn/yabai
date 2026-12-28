@testable import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import Foundation
import Synchronization
import Testing

@MainActor private final class CoverGrid {
  let scope = TaskScope()
  let policy = RemoteSourceConnectivityPolicy()
  let prefetch = LibraryVisibleCoverPrefetcherState()
  let item = coverItem("kavita:item:retry", chapterURL + "17")
  let controller: RemoteCoverController
  var signals = 0
  var errors: [String] = []
  var now = ContinuousClock.now

  init(_ source: TestCoverSource) {
    policy.markReachable(source.sourceType)
    controller = RemoteCoverController(coverDataSources: [source.sourceType: source], coverAccess: [:],
      remoteSourceConnectivityPolicy: policy, visibleLibraryCoverRegistry: VisibleLibraryCoverRegistry(),
      applicationScope: scope)
    controller.retryPolicy.now = { [weak self] in self?.now ?? .now }
    controller.retryPolicy.wait = { try Task.checkCancellation() }
  }

  func show(sleep: LibraryScreenSleep = { _ in try Task.checkCancellation() }) async throws {
    try await prefetch.run(
      context: "books", generation: controller.coverResetGeneration.value, items: [item],
      visibleIndices: [0], leadingCount: 0, variant: .Grid, scrolling: false, forward: false,
      limit: 2, key: controller.coverPrefetchKeyFor,
      visible: { item, variant in
        self.signals += 1
        self.controller.ensureCoverCached(item: item, variant: variant, scope: self.scope) { [weak self] in
          self?.errors.append($0)
        }
      }, sleep: sleep)
  }

  var url: String? { controller.coverImageUrlFor(item: item, variant: .Grid) }
  var key: String? { controller.coverPrefetchKeyFor(item: item, variant: .Grid) }
}

@MainActor struct VisibleCoverRetryTests {
  @Test func catalogSyncLooksUpOnlyNewAndRevisedVisibleCovers() async throws {
    let lookups = Mutex<[String]>([])
    let grid = CoverGrid(TestCoverSource(source: .GRIMMORY, lookup: { item, _ in
      lookups.withLock { $0.append(item.id) }
      return .init(uri: coverFile, isPersistent: true)
    }))
    defer { grid.scope.cancel() }
    let fixture = RemoteSourceTestFixture()
    let connection = RemoteSourceConnectionController(
      remoteSource: fixture.grimmory, remoteCoverController: grid.controller,
      sourceSyncTimes: .init(suiteName: nil),
      libraryLists: .init(libraryCacheStore: fixture.libraries, pageCacheController: fixture.pages))
    func show(_ books: [ReadableItem], afterSync: Bool = true) async throws -> [String] {
      if afterSync {
        connection.refresh(stateProvider: fixture.stateProvider, updateState: fixture.updateState, scope: fixture.scope)
        try await fixture.drain()
        grid.controller.removeMissingItems(activeItemIds: ModelStringSet(books.map(\.id)))
      }
      try await grid.prefetch.run(
        context: "books", generation: grid.controller.coverResetGeneration.value, items: books,
        visibleIndices: Array(books.indices), leadingCount: 0, variant: .Grid, scrolling: false,
        forward: false, limit: 3, key: grid.controller.coverPrefetchKeyFor,
        visible: { item, variant in
          grid.controller.ensureCoverCached(item: item, variant: variant, scope: grid.scope) { _ in
            Issue.record("Unexpected failure")
          }
        }, sleep: { _ in try Task.checkCancellation() })
      try await drainCoverTasks(grid.scope)
      return lookups.withLock { ids in defer { ids = [] }; return ids.sorted() }
    }
    func book(_ id: String, coverUpdatedOn: Int64 = 1_767_225_600_000) -> ReadableItem {
      coverItem(SourceType.GRIMMORY.remoteItemId(id),
        "https://grimmory.example/api/v1/media/book/\(id)/cover?v=\(coverUpdatedOn)", source: .GRIMMORY)
    }
    let a = book("1"), b = book("2")
    let revised = book("2", coverUpdatedOn: 1_767_312_000_000)
    let c = book("3")
    #expect(try await show([a, b], afterSync: false) == [a.id, b.id])
    #expect(try await show([a, b]) == [])
    #expect(grid.controller.coverResetGeneration.value == 0)
    #expect(try await show([a.copy { $0.title = "Renamed" }, revised]) == [b.id])
    #expect(try await show([revised, c]) == [c.id])
    #expect(fixture.grimmory.requests(.sync).count == 3)
  }

  @Test func catalogSyncRearmsAMissingCoverOnceWhenServerReturns() async throws {
    let available = Mutex(false)
    let source = TestCoverSource(fetch: { _ in available.withLock { $0 } ? coverFile : nil })
    let grid = CoverGrid(source)
    defer { grid.scope.cancel() }
    let fixture = RemoteSourceTestFixture()
    let connection = RemoteSourceConnectionController(
      remoteSource: fixture.kavita, remoteCoverController: grid.controller,
      sourceSyncTimes: .init(suiteName: nil),
      libraryLists: .init(libraryCacheStore: fixture.libraries, pageCacheController: fixture.pages))
    try await grid.show()
    try await drainCoverTasks(grid.scope)
    #expect(grid.key == nil)
    grid.policy.markUnavailable(.KAVITA)
    available.withLock { $0 = true }
    grid.policy.markReachable(.KAVITA)
    for _ in 0..<2 {
      connection.refresh(stateProvider: fixture.stateProvider, updateState: fixture.updateState, scope: fixture.scope)
      try await fixture.drain()
      try await grid.show()
      try await drainCoverTasks(grid.scope)
      #expect(grid.url == coverFile.absoluteString)
    }
    #expect(grid.signals == 2)
    #expect(source.requested.withLock { $0 } == [.Grid, .Grid])
  }

  @Test func transientFailureRecoversWithoutAnotherVisibilityPassAndWaitsForIdle() async throws {
    let first = Mutex(true)
    let source = TestCoverSource(fetch: { _ in
      if first.withLock({ value in defer { value = false }; return value }) {
        throw URLError(.networkConnectionLost)
      }
      return coverFile
    })
    let grid = CoverGrid(source)
    defer { grid.scope.cancel() }
    let waiting = ReaderTestGate(), resume = ReaderTestGate()
    grid.controller.retryPolicy.wait = { waiting.open(); try await resume.wait() }
    grid.controller.onLibraryViewportScrollingChanged(isScrolling: true)
    #expect(grid.url == nil)
    try await grid.show()
    try await waiting.wait()
    for _ in 0..<10 {
      #expect(grid.url == nil)
      grid.controller.ensureCoverCached(item: grid.item, variant: .Grid, scope: grid.scope) { _ in
        Issue.record("Duplicate request")
      }
    }
    resume.open()
    try await drainCoverTasks(grid.scope)
    #expect(source.requested.withLock { $0 } == [.Grid, .Grid])
    #expect(grid.errors.isEmpty && grid.signals == 1)
    #expect(grid.url == nil)
    grid.controller.onLibraryViewportScrollingChanged(isScrolling: false)
    #expect(grid.url == coverFile.absoluteString)
    try await grid.show()
    #expect(grid.signals == 1)
  }

  @Test func failedPairRearmsOnlyItsOwnKeyAfterCooldown() async throws {
    let recovered = Mutex(false)
    let source = TestCoverSource(fetch: { _ in
      guard recovered.withLock({ $0 }) else { throw URLError(.timedOut) }
      return coverFile
    })
    let grid = CoverGrid(source)
    defer { grid.scope.cancel() }
    let original = try #require(grid.key)
    let other = grid.item.copy { $0.coverUrl = chapterURL + "18" }
    let otherKey = grid.controller.coverPrefetchKeyFor(item: other, variant: .Grid)
    let otherSize = grid.controller.coverPrefetchKeyFor(item: grid.item, variant: .GridLarge)
    try await grid.show()
    try await drainCoverTasks(grid.scope)
    grid.now += .seconds(29)
    for _ in 0..<20 { try await grid.show() }
    #expect(grid.signals == 1 && grid.errors.count == 1)
    #expect(source.requested.withLock { $0.count } == 2)
    #expect(grid.controller.coverPrefetchKeyFor(item: other, variant: .Grid) == otherKey)
    #expect(grid.controller.coverPrefetchKeyFor(item: grid.item, variant: .GridLarge) == otherSize)
    grid.now += .seconds(1)
    let retry = try #require(grid.key)
    #expect(retry != original)
    recovered.withLock { $0 = true }
    try await grid.show()
    try await drainCoverTasks(grid.scope)
    grid.now += .seconds(120)
    try await grid.show()
    #expect(grid.key == retry && grid.signals == 2)
    #expect(grid.controller.coverResetGeneration.value == 0)
    #expect(grid.url == coverFile.absoluteString)
    #expect(source.requested.withLock { $0.count } == 3)
  }

  @Test func noURIAndNonTransportErrorWaitForNewPass() async throws {
    let attempt = Mutex(0)
    let source = TestCoverSource(fetch: { _ in
      switch attempt.withLock({ $0 += 1; return $0 }) {
      case 1: return nil
      case 2: throw URLError(.userAuthenticationRequired)
      default: return coverFile
      }
    })
    let grid = CoverGrid(source)
    defer { grid.scope.cancel() }
    for count in 1...3 {
      try await grid.show()
      try await drainCoverTasks(grid.scope)
      try await grid.show()
      #expect(grid.signals == count)
      #expect(source.requested.withLock { $0.count } == count)
      grid.now += .seconds(31)
    }
    #expect(grid.errors.count == 1)
    #expect(grid.url == coverFile.absoluteString)
  }

  @Test func offlinePassDoesNotConsumeOnlineSignal() async throws {
    let source = TestCoverSource(fetch: { _ in coverFile })
    let grid = CoverGrid(source)
    defer { grid.scope.cancel() }
    grid.policy.markUnavailable(.KAVITA)
    try await grid.show()
    try await drainCoverTasks(grid.scope)
    #expect(source.requested.withLock { $0.isEmpty })
    grid.policy.markReachable(.KAVITA)
    try await grid.show()
    try await drainCoverTasks(grid.scope)
    #expect(grid.url == coverFile.absoluteString)
    #expect(source.requested.withLock { $0 } == [.Grid])
  }

  @Test func losingConnectivityDuringStaggerDoesNotPinTheOnlineKey() async throws {
    let source = TestCoverSource(fetch: { _ in coverFile })
    let grid = CoverGrid(source)
    defer { grid.scope.cancel() }
    let policy = grid.policy
    try await grid.show { _ in policy.markUnavailable(.KAVITA) }
    try await drainCoverTasks(grid.scope)
    #expect(source.requested.withLock { $0.isEmpty })
    policy.markReachable(.KAVITA)
    try await grid.show()
    try await drainCoverTasks(grid.scope)
    #expect(grid.url == coverFile.absoluteString)
    #expect(source.requested.withLock { $0 } == [.Grid])
  }

  @Test func resetWhileWaitingCancelsRetryAndLeavesNoCooldown() async throws {
    let source = TestCoverSource(fetch: { _ in throw URLError(.timedOut) })
    let grid = CoverGrid(source)
    defer { grid.scope.cancel() }
    let waiting = ReaderTestGate(), resume = ReaderTestGate()
    grid.controller.retryPolicy.wait = { waiting.open(); try await resume.wait() }
    try await grid.show()
    try await waiting.wait()
    try await grid.controller.resetSource(sourceType: .KAVITA)
    resume.open()
    try await drainCoverTasks(grid.scope)
    #expect(source.requested.withLock { $0 } == [.Grid])
    #expect(grid.key?.hasSuffix(":coverv=2") == true)
    #expect(grid.errors.isEmpty)
  }
}
