@testable import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureSettings
import Foundation
import Synchronization
import Testing

struct AppCoverPreloadControllerTest {
  private func kavitaIssue(_ title: String, _ number: String, _ issueTitle: String) -> ReadableItem {
    ReadableItem(id: "kavita:item:\(number)", sourceType: .KAVITA, libraryId: "kavita:library:4",
      remoteId: number, remoteFileType: "2738", title: title, format: .CBZ,
      comicMetadata: ComicMetadata(series: "Best of Archie Americana (2017)", issueTitle: issueTitle,
                                  issueNumber: number))
  }

  @Test func coverPreloadFailuresAreGroupedByIssueWithComicIdentity() throws {
    let issue = kavitaIssue("Golden Age", "1", "Golden Age")
    let failures = [LibraryCoverImageVariant.Grid, .GridLarge].map {
      RemoteCoverPreloadFailure(item: issue, variant: $0, reason: #"{"title":"Not Found","status":404}"#)
    }.toFailureUiItems()
    #expect(failures.count == 1)
    let failure = try #require(failures.first)
    #expect(failure.title == "Best of Archie Americana (2017) - Issue 1 - Golden Age")
    #expect(failure.variant == "2 variants (Grid, GridLarge)")
    #expect(failure.reason == "404 Not Found")
  }

  @Test func pendingCoverPreloadRetriesAreGroupedByIssue() throws {
    let issue = kavitaIssue("Silver Age", "2", "Silver Age")
    let pending = [LibraryCoverImageVariant.ShelfPreview, .Grid, .GridLarge, .GridExtraLarge].map {
      RemoteCoverPreloadTarget(item: issue, variant: $0)
    }.toPendingFailureUiItems()
    #expect(pending.count == 1)
    let retry = try #require(pending.first)
    #expect(retry.title == "Best of Archie Americana (2017) - Issue 2 - Silver Age")
    #expect(retry.variant == "4 variants (ShelfPreview, Grid, GridLarge, ...)")
    #expect(retry.reason == "Retry pending.")
  }

  @Test func addedFailureReasonsKeepOrderDeduplicateAndLimitToEightIssues() {
    let issue = kavitaIssue(" The Long Road ", " 12 ", "issue 12")
    let book = coverItem("book:1").copy { $0.title = "Dune"; $0.format = .EPUB; $0.kind = .BOOK }
    var failures: [RemoteCoverPreloadFailure] = [
      .init(item: issue, variant: .Grid, reason: #" {"status": 503, "title": "Unavailable"} "#),
      .init(item: book, variant: .Detailed, reason: #"{"detail":"unavailable"}"#),
      .init(item: issue, variant: .Grid, reason: " 503 Unavailable "),
      .init(item: issue, variant: .ShelfPreview, reason: "  "),
      .init(item: issue, variant: .Detailed, reason: #"{"status":401}"#),
      .init(item: issue, variant: .GridLarge, reason: #"{"title":"Timed out"}"#),
    ]
    for n in 1...9 {
      failures.append(.init(item: kavitaIssue("Issue \(n)", String(n), "Issue \(n)"), variant: .Grid, reason: "ERR"))
    }
    let ui = failures.toFailureUiItems()
    #expect(ui.count == 8)
    #expect(ui.first == .init(title: "Best of Archie Americana (2017) - Issue 12 - The Long Road",
      variant: "4 variants (Grid, ShelfPreview, Detailed, ...)",
      reason: "503 Unavailable; Remote cover request failed.; 401; Timed out"))
    #expect(ui.dropFirst().first == .init(title: "Dune", variant: "Detailed", reason: "Remote cover request failed."))
    #expect(ui.last?.title == "Best of Archie Americana (2017) - Issue 6")
  }

  @Test @MainActor func finding5SameTurnClear() async throws {
    let finish = ReaderTestGate()
    let source = TestCoverSource(cached: .init(uri: coverFile, isPersistent: true), clear: { try await finish.wait() })
    let scope = TaskScope()
    let remote = coverController(source, scope)
    let app = AppCoverPreloadController(remoteCoverPreloader: testPreloader(source), remoteCoverController: remote)
    let state = CoverState()
    let item = try #require(state.read().items.first)
    #expect(remote.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
    app.clearCachedCovers(sourceType: .KAVITA, updateState: state.write, scope: scope)
    #expect(state.ui.message == "Removing cover cache.")
    #expect(remote.coverResetGeneration.value == 1)
    #expect(remote.coverImageUrlFor(item: item, variant: .Grid) == nil)
    finish.open()
    try await drainCoverTasks(scope)
    #expect(remote.coverResetGeneration.value == 2)
    #expect(state.ui.message == "Cover cache removed.")
    #expect(remote.coverImageUrlFor(item: item, variant: .Grid) == nil)
  }

  @Test @MainActor func finding5OfflineThenClear() async throws {
    let scope = TaskScope()
    let source = TestCoverSource()
    let remote = coverController(source, scope)
    let app = AppCoverPreloadController(remoteCoverPreloader: testPreloader(source, online: false),
                                        remoteCoverController: remote)
    let state = CoverState()
    try app.preloadCovers(sourceType: .KAVITA, stateProvider: state.read, updateState: state.write, scope: scope)
    try await drainCoverTasks(scope)
    #expect(state.ui.message == "Preloaded 0 of 5 covers; 5 failed.")
    #expect(state.ui.isError)
    #expect(!state.ui.isRunning)
    app.clearCachedCovers(sourceType: .KAVITA, updateState: state.write, scope: scope)
    #expect(state.ui.isClearingCache)
    #expect(remote.coverResetGeneration.value == 1)
    try await drainCoverTasks(scope)
    #expect(remote.coverResetGeneration.value == 2)
    #expect(state.ui.message == "Cover cache removed.")
    #expect(source.requested.withLock { $0.isEmpty })
  }

  @Test @MainActor func finding5OfflineRetryCompletesBeforeCancel() async throws {
    let scope = TaskScope()
    let source = TestCoverSource()
    let policy = RemoteSourceConnectivityPolicy()
    policy.markReachable(.KAVITA)
    let preloader = RemoteCoverPreloader(coverDataSources: [.KAVITA: source], remoteSourceConnectivityPolicy: policy)
    let app = AppCoverPreloadController(remoteCoverPreloader: preloader, remoteCoverController: coverController(source, scope))
    let state = CoverState()
    try app.preloadCovers(sourceType: .KAVITA, stateProvider: state.read, updateState: state.write, scope: scope)
    try await drainCoverTasks(scope)
    #expect(state.ui.isError)
    policy.markUnavailable(.KAVITA)
    app.retryFailedCovers(sourceType: .KAVITA, stateProvider: state.read, updateState: state.write, scope: scope)
    try await drainCoverTasks(scope)
    app.cancelPreload(sourceType: .KAVITA, updateState: state.write)
    #expect(!state.ui.isRunning && state.ui.isError && state.ui.progressFraction == 1)
    #expect(state.ui.message == "Preloaded 0 of 5 covers; 5 failed.")
    #expect(state.ui.result == CoverPreloadSummary(loaded: 0, total: 5, failedTitles: 1))
    #expect(state.ui.failedItems.count == 1)
    try await drainCoverTasks(scope)
    #expect(source.requested.withLock { $0.count } == 5)
    policy.markReachable(.KAVITA)
    app.retryFailedCovers(sourceType: .KAVITA, stateProvider: state.read, updateState: state.write, scope: scope)
    try await drainCoverTasks(scope)
    #expect(source.requested.withLock { $0.count } == 10)
  }

  @Test @MainActor func addedCancellationAndResetOfSourcePreload() async throws {
    let start = ReaderTestGate(), finish = ReaderTestGate()
    let clears = CurrentValueFlow(0)
    let source = TestCoverSource(fetch: { _ in
      start.open()
      try await finish.wait()
      return coverFile
    }, clear: { clears.update { $0 += 1 } })
    let scope = TaskScope()
    defer { scope.cancel() }
    let remote = coverController(source, scope)
    let app = AppCoverPreloadController(remoteCoverPreloader: testPreloader(source), remoteCoverController: remote)
    let state = CoverState()
    try app.preloadCovers(sourceType: .KAVITA, stateProvider: state.read, updateState: state.write, scope: scope)
    try await start.wait()
    app.clearCachedCovers(sourceType: .KAVITA, updateState: state.write, scope: scope)
    #expect(clears.value == 0)
    #expect(state.ui.progressLabel == "0 / 5 covers")
    app.cancelPreload(sourceType: .KAVITA, updateState: state.write)
    #expect(state.ui.message == "Cancelling cover preload at 0 of 5 covers.")
    finish.open()
    try await drainCoverTasks(scope)
    #expect(state.ui.isRunning)
    #expect(state.ui.message == "Cancelling cover preload at 0 of 5 covers.")
    app.clearCachedCovers(sourceType: .KAVITA, updateState: state.write, scope: scope)
    app.clearCachedCovers(sourceType: .KAVITA, updateState: state.write, scope: scope)
    #expect(state.ui.isClearingCache)
    try await drainCoverTasks(scope)
    #expect(clears.value == 1)
    #expect(remote.coverResetGeneration.value == 2)
    #expect(state.ui == CoverPreloadUiState(message: "Cover cache removed."))
    #expect(state.read().connection(.GRIMMORY).coverPreload == CoverPreloadUiState())
  }

  @Test @MainActor func addedRetryFetchesOnlyFailedVariantsThenClearsFailures() async throws {
    let retry = CurrentValueFlow(false)
    let source = TestCoverSource(lookup: { _, _ in nil }, fetch: { variant in
      variant == .Detailed && !retry.value ? nil : coverFile
    })
    let scope = TaskScope()
    let app = AppCoverPreloadController(remoteCoverPreloader: testPreloader(source),
                                        remoteCoverController: coverController(source, scope))
    let state = CoverState()
    try app.preloadCovers(sourceType: .KAVITA, stateProvider: state.read, updateState: state.write, scope: scope)
    try await drainCoverTasks(scope)
    #expect(state.ui.message == "Preloaded 4 of 5 covers; 1 failed.")
    #expect(state.ui.result == CoverPreloadSummary(loaded: 4, total: 5, failedTitles: 1))
    #expect(state.ui.result?.fraction == 0.8)
    #expect(state.ui.failedItems.first?.variant == "Detailed")
    retry.set(true)
    app.retryFailedCovers(sourceType: .KAVITA, stateProvider: state.read, updateState: state.write, scope: scope)
    try await drainCoverTasks(scope)
    #expect(state.ui.message == "Preloaded 1 covers.")
    #expect(state.ui.result == CoverPreloadSummary(loaded: 1, total: 1, failedTitles: 0))
    #expect(state.ui.failedItems.isEmpty)
    #expect(source.requested.withLock { $0.count } == 6)
    #expect(source.requested.withLock { $0.last } == .Detailed)
  }
}

@MainActor private final class CoverState {
  var state = AppUiState(items: [coverItem().copy { $0.kind = .BOOK; $0.format = .EPUB }])
  var ui: CoverPreloadUiState { state.connection(.KAVITA).coverPreload }
  func read() -> AppUiState { state }
  func write(_ change: (AppUiState) -> AppUiState) { state = change(state) }
}
