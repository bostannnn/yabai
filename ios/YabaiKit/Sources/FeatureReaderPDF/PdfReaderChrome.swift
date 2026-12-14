import CoreModel
import FeatureReaderCore
import Foundation
import Observation
import Synchronization

public enum PdfPreviewDefaults {
  public static let widthRatio: Float = 0.73
  public static let stripTag = "pdf-page-preview-strip"
  public static let maximumEntries = 64
  public static let renderLongEdge = 420
  public static let thumbnailHeight: Float = 70
}
public enum PdfReaderPhoneLayout {
  public static func stripHeight(width: Float, height: Float) -> Float? {
    width <= height ? PdfPreviewDefaults.thumbnailHeight : nil
  }
}
public final class PdfPreviewBitmapCache: Sendable {
  private struct State { var entries: [Int: PdfReadyPage] = [:]; var order: [Int] = []; var closed = false }
  private let state = Mutex(State())
  private let maximum: Int
  public init(maxEntries: Int = PdfPreviewDefaults.maximumEntries) { maximum = max(0, maxEntries) }
  public func get(pageIndex: Int) -> PdfReadyPage? {
    state.withLock { state in
      guard !state.closed, let result = state.entries[pageIndex] else { return nil }
      state.order.removeAll { $0 == pageIndex }; state.order.append(pageIndex)
      return result
    }
  }
  public func put(pageIndex: Int, state page: PdfReadyPage) {
    state.withLock { state in
      guard !state.closed else { return }
      state.order.removeAll { $0 == pageIndex }; state.order.append(pageIndex); state.entries[pageIndex] = page
      while state.order.count > maximum, let oldest = state.order.first {
        state.order.removeFirst(); state.entries[oldest] = nil
      }
    }
  }
  public func clear() { state.withLock { $0.closed = true; $0.entries.removeAll(); $0.order.removeAll() } }
  public var count: Int { state.withLock { $0.entries.count } }
}
@MainActor @Observable public final class PdfPreviewState {
  public let cache = PdfPreviewBitmapCache()
  public private(set) var isClosed = false
  public init() {}
  public func load(document: URL, page: Int, renderer: PdfPageRenderer) async throws -> PdfPageRenderState {
    guard !isClosed else { return .Empty }
    if let ready = cache.get(pageIndex: page) { return .Ready(ready) }
    let result = try await renderer(document, page, PdfPreviewDefaults.renderLongEdge)
    try Task.checkCancellation()
    guard !isClosed else { return .Empty }
    if let ready = result.ready { cache.put(pageIndex: page, state: ready) }
    return result
  }
  public func close() { isClosed = true; cache.clear() }
}

/// The produceState owner shared by a mounted strip cell and the pager's neighbour cell.
@MainActor @Observable final class PdfPreviewItemState {
  private(set) var result: PdfPageRenderState = .Loading
  // Lazy strip cells may retain their State after disappearing. Leave the
  // off-screen image with the bounded LRU alone.
  func clear() { result = .Loading }
  func load(screen: PdfReaderScreenState, index: Int) async throws {
    let value = try await screen.loadPreview(index)
    try Task.checkCancellation()
    result = value
  }
}
