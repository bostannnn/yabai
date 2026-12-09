import CoreModel

public struct LibraryRefreshTopBarState: Hashable, Sendable, ModelCopying {
  public var isVisible: Bool
  public var isEnabled: Bool
  public var isRefreshing: Bool
  public init(isVisible: Bool = false, isEnabled: Bool = false, isRefreshing: Bool = false) {
    self.isVisible = isVisible
    self.isEnabled = isEnabled
    self.isRefreshing = isRefreshing
  }
}
