import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureLibraryCovers
import FeatureLists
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
}
