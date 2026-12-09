import CoreModel

public struct LibraryRefreshAction: Sendable, ModelCopying {
  public var enabled: Bool
  public var refreshing: Bool
  public var onRefresh: @Sendable () -> Void
  public init(enabled: Bool, refreshing: Bool, onRefresh: @escaping @Sendable () -> Void) {
    self.enabled = enabled
    self.refreshing = refreshing
    self.onRefresh = onRefresh
  }
}
