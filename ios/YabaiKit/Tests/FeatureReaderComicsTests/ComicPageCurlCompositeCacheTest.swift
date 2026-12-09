import CoreGraphics
import CoreModel
import FeatureReaderCore
import Foundation
import Synchronization
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicPageCurlCompositeCacheTest {
  let black = ReaderColor(red: 0, green: 0, blue: 0)
  let size = ReaderIntSize(width: 120, height: 180)
  func spreads(_ count: Int) -> [ComicPageSpread] {
    buildComicPageSpreads(
      pages: samplePages(count: count), readingDirection: .ltr, useDoublePageSpreads: false,
      pageMetadataById: [:])
  }
  @Test("prewarm keeps two spreads ahead and prunes old composites") func prewarm() async throws {
    let spreads = spreads(5)
    let cache = ComicPageCurlCompositeCache(canvasColor: black)
    let source = TestCurlCachePageSource()
    try await cache.prewarm(
      item: comicItem(), spreads: spreads, settledSpreadIndex: 2, pageSource: source,
      canvasSize: size, pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0)
    #expect(cache.cachedCompositeCount == 5)
    for i in 0...3 {
      #expect(
        cache.compositeFor(spread: spreads[i], canvasSize: size, pageFitMode: .FitPage) != nil)
    }
    try await cache.prewarm(
      item: comicItem(), spreads: spreads, settledSpreadIndex: 4, pageSource: source,
      canvasSize: size, pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0)
    #expect(cache.cachedCompositeCount == 3)
    #expect(cache.compositeFor(spread: spreads[1], canvasSize: size, pageFitMode: .FitPage) == nil)
    for i in 3...4 {
      #expect(
        cache.compositeFor(spread: spreads[i], canvasSize: size, pageFitMode: .FitPage) != nil)
    }
  }
  @Test("added: finished loads leave no load bookkeeping after pruning and clear")
  func finishedLoadsLeaveNoBookkeeping() async throws {
    let spreads = spreads(40)
    let cache = ComicPageCurlCompositeCache(canvasColor: black)
    let source = TestCurlCachePageSource()
    for index in spreads.indices {
      try await cache.prewarm(
        item: comicItem(), spreads: spreads, settledSpreadIndex: index, pageSource: source,
        canvasSize: size, pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0)
      #expect(cache.cachedCompositeCount <= 5)
      #expect(cache.activeLoadKeyCount == 0)
    }
    cache.clear()
    #expect(cache.cachedCompositeCount == 0)
    #expect(cache.activeLoadKeyCount == 0)
  }
  @Test("failed adjacent composite stays unavailable for pager fallback") func failed() async throws
  {
    let spreads = spreads(3)
    let cache = ComicPageCurlCompositeCache(canvasColor: black)
    try await cache.prewarm(
      item: comicItem(), spreads: spreads, settledSpreadIndex: 0,
      pageSource: TestCurlCachePageSource(failingPageIds: ["page-1"]), canvasSize: size,
      pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0)
    #expect(cache.compositeFor(spread: spreads[0], canvasSize: size, pageFitMode: .FitPage) != nil)
    #expect(cache.compositeFor(spread: spreads[1], canvasSize: size, pageFitMode: .FitPage) == nil)
  }
  @Test("on demand turn shares in flight prewarm instead of rasterizing twice") func deduplicated()
    async throws
  {
    let spread = try kotlinSingle(spreads(1))
    let cache = ComicPageCurlCompositeCache(canvasColor: black)
    let source = GatedCurlCachePageSource()
    let first = Task {
      try await cache.getOrLoad(
        item: comicItem(), spread: spread, pageSource: source, canvasSize: size,
        pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0)
    }
    try await eventually { source.calls == 1 }
    let second = Task {
      try await cache.getOrLoad(
        item: comicItem(), spread: spread, pageSource: source, canvasSize: size,
        pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0, priority: .Visible)
    }
    source.release.set(true)
    let a = try #require(await first.value)
    let b = try #require(await second.value)
    #expect(a.image === b.image)
    #expect(source.calls == 1)
  }
  @Test("clearing during a load prevents stale images returning to cache") func clearDuringLoad()
    async throws
  {
    let spread = try kotlinSingle(spreads(1))
    let cache = ComicPageCurlCompositeCache(canvasColor: black)
    let source = GatedCurlCachePageSource()
    let load = Task {
      try await cache.getOrLoad(
        item: comicItem(), spread: spread, pageSource: source, canvasSize: size,
        pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0)
    }
    try await eventually { source.calls == 1 }
    cache.clear()
    source.release.set(true)
    #expect(try await load.value == nil)
    #expect(cache.cachedCompositeCount == 0)
  }
  @Test("cancelled prewarm does not populate stale composites") func cancelPrewarm() async throws {
    let spreads = spreads(3)
    let cache = ComicPageCurlCompositeCache(canvasColor: black)
    let source = GatedCurlCachePageSource()
    let task = Task {
      try await cache.prewarm(
        item: comicItem(), spreads: spreads, settledSpreadIndex: 1, pageSource: source,
        canvasSize: size, pageFitMode: .FitPage, stitchedSpreadOverlapPx: 0)
    }
    try await eventually { source.calls > 0 }
    task.cancel()
    do {
      try await task.value
      Issue.record("Expected cancellation")
    } catch is CancellationError {} catch { throw error }
    #expect(cache.cachedCompositeCount == 0)
  }
}
final class TestCurlCachePageSource: ComicPageSource {
  let failingPageIds: ModelStringSet
  init(failingPageIds: ModelStringSet = []) { self.failingPageIds = failingPageIds }
  func getPages(item: ReadableItem) -> [ComicPageSpec] { [] }
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult
  {
    if failingPageIds.contains(page.id) { return .failure("missing test page") }
    return .success(try solidBitmap(width: 24, height: 36, color: .init(red: 0, green: 0, blue: 0)))
  }
}
final class GatedCurlCachePageSource: ComicPageSource {
  let release = CurrentValueFlow(false)
  private let callCount = Mutex(0)
  var calls: Int { callCount.withLock { $0 } }
  func getPages(item: ReadableItem) -> [ComicPageSpec] { [] }
  func loadPageImage(item: ReadableItem, page: ComicPageSpec, priority: ComicPageLoadPriority)
    async throws -> ComicPageLoadResult
  {
    callCount.withLock { $0 += 1 }
    for try await open in release {
      if open { break }
      try Task.checkCancellation()
    }
    try Task.checkCancellation()
    return .success(try solidBitmap(width: 24, height: 36, color: .init(red: 0, green: 0, blue: 0)))
  }
}

/// Kotlin's `single()`: the one element, or a failed test when there are none or several.
func kotlinSingle<Element>(
  _ elements: [Element], sourceLocation: SourceLocation = #_sourceLocation
) throws -> Element {
  #expect(elements.count == 1, sourceLocation: sourceLocation)
  return try #require(elements.count == 1 ? elements.first : nil, sourceLocation: sourceLocation)
}
