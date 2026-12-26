import CoreModel
import Foundation
import Observation
import Synchronization

public enum PdfPreviewDefaults {
  public static let widthRatio: Float = 0.73
  public static let stripTag = "pdf-page-preview-strip"
  public static let maximumEntries = 64
  public static let renderLongEdge = 420
  static let parallelRenders = 2
  static let aspectBounds: ClosedRange<Float> = 0.4...1.9
}

func pdfThumbnailAspect(width: Int, height: Int) -> Float {
  guard width > 0, height > 0 else { return PdfPreviewDefaults.widthRatio }
  let bounds = PdfPreviewDefaults.aspectBounds
  return clamped(Float(width) / Float(height), bounds.lowerBound, bounds.upperBound)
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

/// Strip, picker and neighbour tiles can overlap. A render belongs to all its
/// waiting tiles and is cancelled only when its last tile goes away.
@MainActor public final class PdfPreviewState {
  private final class Request {
    let render: @Sendable () async throws -> PdfPageRenderState
    var tiles: [UUID: CheckedContinuation<PdfPageRenderState, any Error>] = [:]
    var task: Task<Void, Never>?

    init(render: @escaping @Sendable () async throws -> PdfPageRenderState) {
      self.render = render
    }
  }

  public let cache: PdfPreviewBitmapCache
  public private(set) var isClosed = false
  private var requests: [Int: Request] = [:]
  private var queue: [Int] = []
  private var running = 0

  public init(maxEntries: Int = PdfPreviewDefaults.maximumEntries) {
    cache = PdfPreviewBitmapCache(maxEntries: maxEntries)
  }

  public func load(document: URL, page: Int, renderer: @escaping PdfPageRenderer) async throws -> PdfPageRenderState {
    try Task.checkCancellation()
    guard !isClosed else { return .Empty }
    if let ready = cache.get(pageIndex: page) { return .Ready(ready) }
    let tile = UUID()
    let result: PdfPageRenderState = try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        if let request = requests[page] {
          request.tiles[tile] = continuation
        } else {
          let request = Request { try await renderer(document, page, PdfPreviewDefaults.renderLongEdge) }
          request.tiles[tile] = continuation
          requests[page] = request
          queue.append(page)
          startQueued()
        }
      }
    } onCancel: {
      Task { @MainActor in self.cancel(page: page, tile: tile) }
    }
    try Task.checkCancellation()
    return result
  }

  private func startQueued() {
    while running < PdfPreviewDefaults.parallelRenders, let page = queue.first {
      queue.removeFirst()
      guard let request = requests[page] else { continue }
      running += 1
      request.task = Task {
        let result: Result<PdfPageRenderState, any Error>
        do {
          try Task.checkCancellation()
          result = .success(try await request.render())
        } catch { result = .failure(error) }
        running -= 1
        // A cancelled draw may finish after a replacement request for the same page.
        if requests[page] === request {
          requests[page] = nil
          if case .success(.Ready(let picture)) = result { cache.put(pageIndex: page, state: picture) }
          for tile in request.tiles.values { tile.resume(with: result) }
        }
        startQueued()
      }
    }
  }

  private func cancel(page: Int, tile: UUID) {
    guard let request = requests[page], let waiter = request.tiles.removeValue(forKey: tile) else { return }
    waiter.resume(throwing: CancellationError())
    if request.tiles.isEmpty {
      requests[page] = nil
      queue.removeAll { $0 == page }
      request.task?.cancel()
    }
  }

  public func close() {
    isClosed = true
    cache.clear()
    queue.removeAll()
    for request in requests.values {
      request.task?.cancel()
      for tile in request.tiles.values { tile.resume(returning: .Empty) }
    }
    requests.removeAll()
  }
}

@MainActor @Observable final class PdfPreviewItemState {
  private(set) var result: PdfPageRenderState = .Loading
  private(set) var shouldFade = false

  // Lazy cells can keep their state off screen. Only the LRU should keep the picture.
  func clear() {
    result = .Loading
    shouldFade = false
  }

  func load(screen: PdfReaderScreenState, index: Int) async throws {
    try Task.checkCancellation()
    if let cached = screen.previews.cache.get(pageIndex: index) {
      shouldFade = false
      result = .Ready(cached)
      return
    }
    let value = try await screen.loadPreview(index)
    try Task.checkCancellation()
    shouldFade = value.ready != nil
    result = value
  }
}
