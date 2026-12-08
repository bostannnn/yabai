import Foundation

#if os(iOS)
  import UIKit

  /// One display-link tick per await. The link is invalidated on delivery or cancellation, so it
  /// cannot retain an idle reader. Each animation receives its own independent frame subscription.
  public struct ReaderDisplayLinkFrameClock: ReaderFrameClock {
    public init() {}
    public func nextFrameNanos() async throws -> Int64 {
      let waiter = await DisplayLinkWaiter()
      return try await withTaskCancellationHandler {
        try Task.checkCancellation()
        return try await waiter.next()
      } onCancel: {
        Task { @MainActor in waiter.cancel() }
      }
    }
  }
  @MainActor private final class DisplayLinkWaiter: NSObject {
    private var link: CADisplayLink?
    private var continuation: CheckedContinuation<Int64, any Error>?
    private var cancelled = false
    func next() async throws -> Int64 {
      if cancelled { throw CancellationError() }
      return try await withCheckedThrowingContinuation { continuation in
        self.continuation = continuation
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        self.link = link
        link.add(to: .main, forMode: .common)
      }
    }
    @objc private func tick(_ link: CADisplayLink) {
      let time = Int64(link.timestamp * 1_000_000_000)
      link.invalidate()
      self.link = nil
      let continuation = continuation
      self.continuation = nil
      continuation?.resume(returning: time)
    }
    func cancel() {
      cancelled = true
      link?.invalidate()
      link = nil
      let continuation = continuation
      self.continuation = nil
      continuation?.resume(throwing: CancellationError())
    }
  }
#endif
/// UI callers inject this into the existing zoom state; its logic default remains unchanged.
public func readerUIFrameClock() -> any ReaderFrameClock {
  #if os(iOS)
    ReaderDisplayLinkFrameClock()
  #else
    ReaderSystemFrameClock()
  #endif
}
