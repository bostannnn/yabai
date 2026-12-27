@testable import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import FeatureLists
import Synchronization
import Testing

@MainActor struct CoverSnapshotTests {
  @Test func missingRowCannotDownloadOrBlockLaterHydration() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let full = coverItem("kavita:item:7", chapterURL + "7")
    let entry = full.toUserListEntry(position: 0, addedAtEpochMillis: 0).asReadableItem()
    let source = TestCoverSource(fetch: { _ in coverFile })
    let controller = RemoteCoverController(
      coverDataSources: [.KAVITA: source], coverAccess: [:],
      visibleLibraryCoverRegistry: .init(), applicationScope: scope, lookup: { _ in nil })
    controller.ensureCoverCached(item: entry, variant: .Grid, scope: scope) { _ in Issue.record("Unexpected error") }
    try await drainCoverTasks(scope)
    #expect(source.requested.withLock { $0.isEmpty })
    #expect(controller.coverImageUrlFor(item: entry, variant: .Grid) == nil)
    controller.ensureCoverCached(item: full, variant: .Grid, scope: scope) { _ in Issue.record("Unexpected error") }
    try await drainCoverTasks(scope)
    #expect(source.requested.withLock { $0 } == [.Grid])
    #expect(controller.coverImageUrlFor(item: full, variant: .Grid) == coverFile.absoluteString)
  }

  @Test func offlineSnapshotResolvesWithoutDownloadAndWarmsOnce() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let full = coverItem("grimmory:item:1", "https://example.test/1", source: .GRIMMORY)
    let entry = full.toUserListEntry(position: 0, addedAtEpochMillis: 0).asReadableItem()
    let policy = RemoteSourceConnectivityPolicy()
    policy.markUnavailable(.GRIMMORY)
    let source = TestCoverSource(source: .GRIMMORY, lookup: { book, _ in
      book.remoteId == full.remoteId ? .init(uri: coverFile, isPersistent: true) : nil
    })
    let controller = RemoteCoverController(
      coverDataSources: [.GRIMMORY: source], coverAccess: [:], remoteSourceConnectivityPolicy: policy,
      visibleLibraryCoverRegistry: .init(), applicationScope: scope, lookup: { _ in full })
    controller.prepareSource(sourceType: .GRIMMORY)
    #expect(controller.coverImageUrlFor(item: entry, variant: .Grid) == nil)
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: entry, variant: .Grid) == coverFile.absoluteString)
    #expect(source.warmCalls.withLock { $0 } == 1)
    #expect(source.requested.withLock { $0.isEmpty })
  }

  @Test func aMissingCoverAsksAServerNobodyHasTalkedToYetOnce() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let policy = RemoteSourceConnectivityPolicy()
    let server = CountingHealthCheck()
    let source = TestCoverSource(fetch: { _ in coverFile })
    let controller = RemoteCoverController(
      coverDataSources: [.KAVITA: source], coverAccess: [:], remoteSourceConnectivityPolicy: policy,
      connectivity: .init(healthChecks: [server], remoteSourceConnectivityPolicy: policy),
      visibleLibraryCoverRegistry: .init(), applicationScope: scope)
    let book = coverItem("kavita:item:7", chapterURL + "7")
    func ask(_ book: ReadableItem) async throws {
      controller.ensureCoverCached(item: book, variant: .Grid, scope: scope) { _ in Issue.record("Unexpected error") }
      try await drainCoverTasks(scope)
    }
    let before = controller.coverPrefetchKeyFor(item: book, variant: .Grid)
    try await ask(book)
    #expect(server.checks.withLock { $0 } == 1)
    #expect(source.requested.withLock { $0.isEmpty })
    #expect(policy.isReachable(.KAVITA))
    #expect(controller.coverPrefetchKeyFor(item: book, variant: .Grid) != before)
    try await ask(book)
    #expect(source.requested.withLock { $0 } == [.Grid])

    // A server that went away has its own way back, and a second blank one isn't asked again.
    let other = coverItem("kavita:item:8", chapterURL + "8")
    try await source.clearCachedCovers()
    policy.markUnavailable(.KAVITA)
    try await ask(other)
    policy.clear(.KAVITA)
    try await ask(other)
    #expect(server.checks.withLock { $0 } == 1)
  }
}

private final class CountingHealthCheck: RemoteSourceHealthCheck {
  let sourceType = SourceType.KAVITA
  let checks = Mutex(0)
  func consumeStartupProbeBudget() -> Bool { false }
  func beginCheck() -> RemoteSourceProbe<RemoteSourceHealthCheckResult> {
    checks.withLock { $0 += 1 }
    return .immediate(.online)
  }
}
