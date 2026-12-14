@testable import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureLibrary
import Foundation
import Synchronization
import Testing

@MainActor struct RemoteCoverControllerTest {
  let scope = TaskScope()
  let cached = CachedRemoteCover(uri: coverFile, isPersistent: true)

  @Test func coverImageUrlForReturnsCachedFileImmediatelyWhenWarmCacheExists() {
    let controller = coverController(.init(cached: cached), scope)
    let item = coverItem("kavita:item:issue-cached", chapterURL + "99&apiKey=token-1")
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
  }

  @Test func coverImageUrlForReturnsALocalImportsOwnCoverFile() {
    let controller = coverController(.init(), scope)
    var item = coverItem("comic-local-1", "file:///data/user/0/app/files/imported-cover-cache/comic-local-1.1.jpg",
                         source: .LOCAL)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == item.coverUrl)
    item.coverUrl = nil
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == nil)
  }

  @Test func coverImageUrlForReturnsCachedFileImmediatelyWhileViewportIsScrolling() {
    let controller = coverController(.init(cached: cached), scope)
    let item = coverItem("kavita:item:issue-scrolling", chapterURL + "100&apiKey=token-1")
    controller.onLibraryViewportScrollingChanged(isScrolling: true)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
    controller.onLibraryViewportScrollingChanged(isScrolling: false)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
  }

  @Test func ensureCoverCachedSkipsBackgroundFetchWhenExactPersistentVariantAlreadyCached() async throws {
    let source = TestCoverSource(cached: cached)
    let controller = coverController(source, scope)
    let item = coverItem("kavita:item:issue-cached", chapterURL + "issue-cached")
    controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { _ in }
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
    #expect(source.requested.withLock { $0.count } == 0)
  }

  @Test func ensureCoverCachedDefersBackgroundCoverCompletionWhileViewportIsScrolling() async throws {
    let start = ReaderTestGate(), finish = ReaderTestGate()
    let source = TestCoverSource(fallback: true, lookup: { _, _ in nil }, fetch: { _ in
      start.open()
      try await finish.wait()
      return coverFile
    })
    let controller = coverController(source, scope)
    let item = coverItem("kavita:item:issue-scrolling-completion", chapterURL + "issue-scrolling-completion")
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == item.coverUrl)
    controller.onLibraryViewportScrollingChanged(isScrolling: true)
    controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { _ in }
    try await start.wait()
    finish.open()
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == item.coverUrl)
    controller.onLibraryViewportScrollingChanged(isScrolling: false)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
  }

  @Test func ensureCoverCachedBackfillsThumbnailWhenOnlyPersistentFallbackCoverExists() async throws {
    let thumbnail = URL(fileURLWithPath: "/tmp/persistent-kavita-cover-grid.jpg")
    let source = TestCoverSource(
      cached: .init(uri: coverFile, isPersistent: true, matchesRequestedVariant: false), fetch: { _ in thumbnail })
    let controller = coverController(source, scope)
    let item = coverItem("kavita:item:issue-backfill", chapterURL + "issue-backfill")
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
    controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { _ in }
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == thumbnail.absoluteString)
    #expect(source.requested.withLock { $0.count } == 1)
  }

  @Test func clearSourceIgnoresStaleCoverFetchCompletions() async throws {
    let start = ReaderTestGate()
    let response = Mutex<CheckedContinuation<URL?, Never>?>(nil)
    let source = TestCoverSource(fallback: true, lookup: { _, _ in nil }, fetch: { _ in
      // Deliver a late response even when the request task was cancelled.
      await withCheckedContinuation { continuation in
        response.withLock { $0 = continuation }
        start.open()
      }
    })
    let controller = coverController(source, scope)
    let item = coverItem("kavita:item:issue-1", chapterURL + "issue-1")
    controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { _ in }
    try await start.wait()
    controller.clearSource(sourceType: .KAVITA)
    let continuation = try #require(response.withLock { $0 })
    continuation.resume(returning: URL(fileURLWithPath: "/tmp/stale-kavita-cover.png"))
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == item.coverUrl)
  }

  @Test func ensureCoverCachedMigratesLegacyFileCoversIntoPersistentState() async throws {
    let legacy = URL(fileURLWithPath: "/tmp/legacy-kavita-cover.png")
    let controller = coverController(.init(fallback: true, cached: .init(uri: legacy, isPersistent: false),
                                          fetch: { _ in coverFile }), scope)
    let item = coverItem("kavita:item:issue-2", chapterURL + "issue-2")
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == legacy.absoluteString)
    controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { _ in }
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == coverFile.absoluteString)
  }

  @Test func resetSourceBlocksSynchronousCacheRehydrationUntilDeleteCompletes() async throws {
    let start = ReaderTestGate(), finish = ReaderTestGate()
    let stale = URL(fileURLWithPath: "/tmp/stale-kavita-cover.png")
    let source = TestCoverSource(fallback: true, cached: .init(uri: stale, isPersistent: true), clear: {
      start.open()
      try await finish.wait()
    })
    let controller = coverController(source, scope)
    let item = coverItem("kavita:item:issue-3", chapterURL + "issue-3")
    controller.ensureCoverCached(item: item, variant: .Grid, scope: scope) { _ in }
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == stale.absoluteString)
    async let reset: Void = controller.resetSource(sourceType: .KAVITA)
    try await start.wait()
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == chapterURL + "issue-3#coverv=1")
    finish.open()
    try await reset
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == chapterURL + "issue-3#coverv=2")
  }

  @Test func coverResetGenerationTicksOnACatalogSyncRefreshAndOnAReset() async throws {
    let controller = coverController(.init(), scope)
    #expect(controller.coverResetGeneration.value == 0)
    controller.refreshSourceAfterCatalogSync(sourceType: .KAVITA)
    #expect(controller.coverResetGeneration.value == 1)
    try await controller.resetSource(sourceType: .KAVITA)
    #expect(controller.coverResetGeneration.value == 3)
  }

  @Test func coverPrefetchKeyChangesAcrossResetForRemoteItemsWithoutCoverUrls() async throws {
    let start = ReaderTestGate(), finish = ReaderTestGate()
    let stale = URL(fileURLWithPath: "/tmp/stale-kavita-series-cover.png")
    let controller = coverController(.init(fallback: true, cached: .init(uri: stale, isPersistent: true), clear: {
      start.open()
      try await finish.wait()
    }), scope)
    let item = ReadableItem(id: "kavita:series:series-1", sourceType: .KAVITA, libraryId: "kavita:library:comics",
      remoteId: "series-1", remoteFileId: "series-1", title: "Series 1", format: .CBZ)
    let key = "remote-cover:kavita:kavita:series:series-1:grid:cover=no-cover-identity:coverv="
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == stale.absoluteString)
    #expect(controller.coverPrefetchKeyFor(item: item, variant: .Grid) == key + "0")
    async let reset: Void = controller.resetSource(sourceType: .KAVITA)
    try await start.wait()
    #expect(controller.coverPrefetchKeyFor(item: item, variant: .Grid) == key + "1")
    finish.open()
    try await reset
    #expect(controller.coverPrefetchKeyFor(item: item, variant: .Grid) == key + "2")
  }

  @Test func coverIdentityKeepsChangedCoverUrlFromReusingStalePresentedUri() {
    let first = coverItem("kavita:item:same-id", chapterURL + "1&apiKey=token-1")
    let second = first.copy { $0.coverUrl = chapterURL + "2&apiKey=token-1" }
    let a = URL(fileURLWithPath: "/tmp/first-cover.png"), b = URL(fileURLWithPath: "/tmp/second-cover.png")
    let urls = [first.coverIdentityFileSegment(): a, second.coverIdentityFileSegment(): b]
    let controller = coverController(.init(lookup: { item, _ in
      urls[item.coverIdentityFileSegment()].map { .init(uri: $0, isPersistent: true) }
    }), scope)
    #expect(controller.coverImageUrlFor(item: first, variant: .Grid) == a.absoluteString)
    #expect(controller.coverImageUrlFor(item: second, variant: .Grid) == b.absoluteString)
    #expect(controller.coverPrefetchKeyFor(item: first, variant: .Grid)
      != controller.coverPrefetchKeyFor(item: second, variant: .Grid))
  }

  @Test func kavitaCoverWaitsForCachedFileInsteadOfUsingRemoteFallback() throws {
    let controller = coverController(.init(), scope)
    let item = coverItem("kavita:item:issue-1", chapterURL + "1&apiKey=token-1")
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == nil)
    let identity = try #require(item.coverIdentityFileSegment())
    #expect(controller.coverPrefetchKeyFor(item: item, variant: .Grid)
      == "remote-cover:kavita:kavita:item:issue-1:grid:cover=\(identity):coverv=0")
  }

  @Test func grimmoryCoverWaitsForCachedFileInsteadOfUsingRemoteFallback() throws {
    let controller = coverController(.init(), scope)
    let item = coverItem("grimmory:item:book-1", "https://grimmory.example/api/v1/media/book/1/thumbnail", source: .GRIMMORY)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == nil)
    let identity = try #require(item.coverIdentityFileSegment())
    #expect(controller.coverPrefetchKeyFor(item: item, variant: .Grid)
      == "remote-cover:grimmory:grimmory:item:book-1:grid:cover=\(identity):coverv=0")
  }

  @Test func prepareSourceWarmsCacheSoCachedKavitaCoverBecomesVisibleWithoutPrefetch() async throws {
    let uri = URL(fileURLWithPath: "/tmp/warmed-kavita-cover.png")
    let warmed = CurrentValueFlow(false)
    let source = TestCoverSource(lookup: { _, _ in
      warmed.value ? .init(uri: uri, isPersistent: true) : nil
    }, warm: { warmed.set(true) })
    let controller = coverController(source, scope)
    let item = coverItem("kavita:item:warm-cache", chapterURL + "7&apiKey=token-1")
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == nil)
    controller.prepareSource(sourceType: .KAVITA)
    try await drainCoverTasks(scope)
    #expect(controller.coverImageUrlFor(item: item, variant: .Grid) == uri.absoluteString)
    #expect(source.warmCalls.withLock { $0 } == 1)
  }
}
