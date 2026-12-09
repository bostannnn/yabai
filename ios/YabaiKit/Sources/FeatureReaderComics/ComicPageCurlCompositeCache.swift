import CoreGraphics
import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Observation

public struct ComicPageCurlComposite: Hashable, Sendable {
  public let image: CGImage
  public let layout: ComicSpreadRasterLayout
  public init(image: CGImage, layout: ComicSpreadRasterLayout) {
    self.image = image
    self.layout = layout
  }
  public static func == (a: Self, b: Self) -> Bool { a.image === b.image && a.layout == b.layout }
  public func hash(into h: inout Hasher) {
    h.combine(ObjectIdentifier(image))
    h.combine(layout)
  }
}
private struct ComicPageCurlCompositeKey: Hashable, Sendable {
  var spreadId: [UInt16]
  var pageIds: [[UInt16]]
  var canvasSize: ReaderIntSize
  var pageFitMode: ComicPageFitMode
}
extension ComicPageSpread {
  fileprivate func compositeKey(_ size: ReaderIntSize, _ fit: ComicPageFitMode)
    -> ComicPageCurlCompositeKey
  {
    .init(
      spreadId: textKey(id), pageIds: pages.map { textKey("\($0.spec.id):\($0.segment.rawValue)") },
      canvasSize: size, pageFitMode: fit)
  }
}
@MainActor @Observable public final class ComicPageCurlCompositeCache {
  private let canvasColor: ReaderColor
  private var composites: [ComicPageCurlCompositeKey: ComicPageCurlComposite] = [:]
  private var order: [ComicPageCurlCompositeKey] = []
  @ObservationIgnored private var loads: [ComicPageCurlCompositeKey: AsyncMutex] = [:]
  // Includes queued callers: a retained permit must not be replaced while anyone can still use it.
  @ObservationIgnored private var activeLoads: [ComicPageCurlCompositeKey: Int] = [:]
  private var generation = 0
  private var retainedKeys = Set<ComicPageCurlCompositeKey>()
  private var cacheCapacity = 5
  public init(canvasColor: ReaderColor) { self.canvasColor = canvasColor }
  public var cachedCompositeCount: Int { composites.count }
  /// Keys with a caller still running or queued; for tests (no Kotlin counterpart).
  var activeLoadKeyCount: Int { activeLoads.count }
  public func clear() {
    traceComicReaderSection(sectionName: "ComicPageCurl.clearCompositeCache") {
      composites.removeAll()
      order.removeAll()
      generation &+= 1
      retainedKeys.removeAll()
      loads = loads.filter { activeLoads[$0.key, default: 0] > 0 }
    }
  }
  public func compositeFor(
    spread: ComicPageSpread?, canvasSize: ReaderIntSize, pageFitMode: ComicPageFitMode
  ) -> ComicPageCurlComposite? {
    guard let spread, canvasSize.width > 0, canvasSize.height > 0 else { return nil }
    return composites[spread.compositeKey(canvasSize, pageFitMode)]
  }
  public func prewarm(
    item: ReadableItem, spreads: [ComicPageSpread], settledSpreadIndex: Int,
    pageSource: any ComicPageSource, canvasSize: ReaderIntSize, pageFitMode: ComicPageFitMode,
    stitchedSpreadOverlapPx: Int
  ) async throws {
    if canvasSize.width <= 0 || canvasSize.height <= 0 || spreads.isEmpty {
      clear()
      try Task.checkCancellation()
      return
    }
    let targets = traceComicReaderSection(sectionName: "ComicPageCurl.preparePrewarmTargets") {
      let bytes = Int64(canvasSize.width) * Int64(canvasSize.height) * 4
      cacheCapacity = clamped(Int(96 * 1024 * 1024 / bytes), 3, 5)
      let targets = Array(
        [
          settledSpreadIndex, settledSpreadIndex + 1, settledSpreadIndex - 1,
          settledSpreadIndex + 2, settledSpreadIndex - 2,
        ].filter { spreads.indices.contains($0) }.prefix(cacheCapacity))
      let keys = Set(targets.map { spreads[$0].compositeKey(canvasSize, pageFitMode) })
      retainOnly(keys)
      retainedKeys = keys
      return targets
    }
    try await withThrowingTaskGroup(of: Void.self) { group in
      for index in targets {
        group.addTask {
          _ = try await self.getOrLoad(
            item: item, spread: spreads[index], pageSource: pageSource, canvasSize: canvasSize,
            pageFitMode: pageFitMode, stitchedSpreadOverlapPx: stitchedSpreadOverlapPx)
        }
      }
      try await group.waitForAll()
    }
    try Task.checkCancellation()
  }
  public func getOrLoad(
    item: ReadableItem, spread: ComicPageSpread, pageSource: any ComicPageSource,
    canvasSize: ReaderIntSize, pageFitMode: ComicPageFitMode, stitchedSpreadOverlapPx: Int,
    priority: ComicPageLoadPriority = .Prefetch
  ) async throws -> ComicPageCurlComposite? {
    try Task.checkCancellation()
    let key = spread.compositeKey(canvasSize, pageFitMode)
    if canvasSize.width <= 0 || canvasSize.height <= 0 { return nil }
    if let cached = composites[key] { return cached }
    let requested = generation
    let lock = loads[key] ?? AsyncMutex()
    loads[key] = lock
    activeLoads[key, default: 0] += 1
    defer {
      let remaining = activeLoads[key, default: 0] - 1
      activeLoads[key] = remaining > 0 ? remaining : nil
    }
    try await lock.lock()
    defer { lock.unlock() }
    if let cached = composites[key] { return cached }
    guard
      let composite = try await Self.loadComposite(
        item: item, spread: spread, pageSource: pageSource, canvasSize: canvasSize,
        pageFitMode: pageFitMode, stitchedSpreadOverlapPx: stitchedSpreadOverlapPx,
        priority: priority, canvasColor: canvasColor)
    else { return nil }
    guard generation == requested else { return nil }
    try Task.checkCancellation()
    if composites[key] == nil { order.append(key) }
    composites[key] = composite
    if composites.count > cacheCapacity {
      retainOnly(retainedKeys.union([key]))
      while composites.count > cacheCapacity, let victim = order.first(where: { $0 != key }) {
        composites[victim] = nil
        order.removeAll { $0 == victim }
      }
    }
    return composite
  }
  @concurrent private static func loadComposite(
    item: ReadableItem, spread: ComicPageSpread, pageSource: any ComicPageSource,
    canvasSize: ReaderIntSize, pageFitMode: ComicPageFitMode, stitchedSpreadOverlapPx: Int,
    priority: ComicPageLoadPriority, canvasColor: ReaderColor
  ) async throws -> ComicPageCurlComposite? {
    do {
      let pages = distinctBy(spread.pages.map(\.spec)) { textKey($0.id) }
      let loaded = try await withThrowingTaskGroup(of: (Int, ComicImage?).self) { group in
        for (index, page) in pages.enumerated() {
          group.addTask {
            do {
              let result = try await pageSource.loadPageImage(
                item: item, page: page, priority: priority)
              return (index, result.image.map(ComicImage.init))
            } catch is CancellationError { throw CancellationError() } catch {
              try Task.checkCancellation()
              return (index, nil)
            }
          }
        }
        var values: [(Int, ComicImage?)] = []
        for try await value in group { values.append(value) }
        return values.sorted { $0.0 < $1.0 }
      }
      try Task.checkCancellation()
      guard loaded.allSatisfy({ $0.1 != nil }) else { return nil }
      let images = ModelStringMap(
        loaded.compactMap { index, image in image.map { (pages[index].id, $0) } })
      let overlap =
        spread.isLikelyStitchedSpread(loadedImagesByPageId: images) ? stitchedSpreadOverlapPx : 0
      let layout = try traceComicReaderSection(sectionName: "ComicPageCurl.layoutComposite") {
        try ComicSpreadRasterizer.layout(
          spread: spread,
          imageSizesByPageId: ModelStringMap(
            images.map {
              ($0.key, ReaderIntSize(width: $0.value.image.width, height: $0.value.image.height))
            }), canvasSize: canvasSize, pageFitMode: pageFitMode, stitchedSpreadOverlapPx: overlap)
      }
      try Task.checkCancellation()
      let image = try traceComicReaderSection(sectionName: "ComicPageCurl.rasterizeComposite") {
        try ComicSpreadRasterizer.rasterize(
          spread: spread, pageImagesById: images, canvasSize: canvasSize, pageFitMode: pageFitMode,
          backgroundColor: canvasColor, stitchedSpreadOverlapPx: overlap)
      }
      try Task.checkCancellation()
      return .init(image: image, layout: layout)
    } catch is CancellationError { throw CancellationError() } catch {
      try Task.checkCancellation()
      return nil
    }
  }
  private func retainOnly(_ keys: Set<ComicPageCurlCompositeKey>) {
    composites = composites.filter { keys.contains($0.key) }
    order.removeAll { !keys.contains($0) }
    loads = loads.filter { keys.contains($0.key) || activeLoads[$0.key, default: 0] > 0 }
  }
}
