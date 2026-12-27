import Foundation

#if os(iOS)
  import UIKit

  public struct ReaderDisplayLinkFrameClock: ReaderFrameClock {
    // The run loop retains this single target. An idle target holds no reader tasks.
    @MainActor private static let waiter = DisplayLinkWaiter { target in
      let link = CADisplayLink(target: target, selector: #selector(DisplayLinkWaiter.tick(_:)))
      link.add(to: .main, forMode: .common)
      return link
    }

    public init() {}
    public func nextFrameNanos() async throws -> Int64 {
      try await Self.waiter.next()
    }
  }
  extension CADisplayLink: ReaderDisplayLink {}
  extension DisplayLinkWaiter {
    @objc func tick(_ link: CADisplayLink) { tick(timestamp: link.timestamp) }
  }
#endif

@MainActor protocol ReaderDisplayLink: AnyObject {
  var isPaused: Bool { get set }
}

@MainActor final class DisplayLinkWaiter: NSObject {
  private let makeLink: @MainActor (DisplayLinkWaiter) -> any ReaderDisplayLink
  private lazy var link = makeLink(self)
  private var continuations: [UInt64: CheckedContinuation<Int64, any Error>] = [:]
  private var nextID: UInt64 = 0

  init(makeLink: @escaping @MainActor (DisplayLinkWaiter) -> any ReaderDisplayLink) {
    self.makeLink = makeLink
  }
  func next() async throws -> Int64 {
    let id = nextID
    nextID &+= 1
    return try await withTaskCancellationHandler {
      try Task.checkCancellation()
      let time = try await withCheckedThrowingContinuation { continuation in
        continuations[id] = continuation
        if continuations.count == 1 { link.isPaused = false }
      }
      try Task.checkCancellation()
      return time
    } onCancel: {
      Task { @MainActor in self.cancel(id) }
    }
  }
  func tick(timestamp: Double) {
    let time = Int64(timestamp * 1_000_000_000)
    link.isPaused = true
    for continuation in continuations.values { continuation.resume(returning: time) }
    continuations.removeAll(keepingCapacity: true)
  }
  private func cancel(_ id: UInt64) {
    guard let continuation = continuations.removeValue(forKey: id) else { return }
    if continuations.isEmpty { link.isPaused = true }
    continuation.resume(throwing: CancellationError())
  }
}
/// UI callers inject this into the existing zoom state; its logic default remains unchanged.
public func readerUIFrameClock() -> any ReaderFrameClock {
  #if os(iOS)
    ReaderDisplayLinkFrameClock()
  #else
    ReaderSystemFrameClock()
  #endif
}
