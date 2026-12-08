import Observation

public struct ReaderOverlaySavedState: Codable, Hashable, Sendable {
  public var isVisible: Bool
  public var interactionTick: Int64
  public init(isVisible: Bool, interactionTick: Int64) {
    self.isVisible = isVisible
    self.interactionTick = interactionTick
  }
}
@MainActor @Observable public final class ReaderOverlayState {
  public private(set) var isVisible: Bool
  public private(set) var interactionTick: Int64
  public init(initialVisibility: Bool = true, initialInteractionTick: Int64 = 0) {
    isVisible = initialVisibility
    interactionTick = initialInteractionTick
  }
  public convenience init(restoring saved: ReaderOverlaySavedState) {
    self.init(initialVisibility: saved.isVisible, initialInteractionTick: saved.interactionTick)
  }
  public var savedState: ReaderOverlaySavedState {
    .init(isVisible: isVisible, interactionTick: interactionTick)
  }
  public func show() {
    isVisible = true
    interactionTick &+= 1
  }
  public func hide() { isVisible = false }
  public func toggle() {
    isVisible.toggle()
    interactionTick &+= 1
  }
}
