import CoreModel
import Foundation
import Observation

@MainActor @Observable public final class LibraryRefreshState {
  public var action: LibraryRefreshAction?
  public var source: SourceType = .LOCAL
  @ObservationIgnored private var waiters: [UUID: CheckedContinuation<Void, Never>] = [:]
  public init() {}
  public var canPullToRefresh: Bool { source != .LOCAL && action != nil }
  public func update(source: SourceType, action: LibraryRefreshAction?) {
    let switchedSource = self.source != source
    self.source = source
    self.action = action
    if switchedSource || action?.refreshing != true {
      let pending = waiters.values
      waiters.removeAll()
      for waiter in pending { waiter.resume() }
    }
  }
  public func pull() async {
    guard canPullToRefresh, let action, action.enabled, !action.refreshing else { return }
    let id = UUID()
    await withTaskCancellationHandler {
      await withCheckedContinuation { continuation in
        if Task.isCancelled {
          continuation.resume()
          return
        }
        waiters[id] = continuation
        action.onRefresh()
      }
    } onCancel: {
      Task { @MainActor [weak self] in self?.waiters.removeValue(forKey: id)?.resume() }
    }
  }
}
