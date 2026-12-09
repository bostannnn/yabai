import Observation

@MainActor @Observable public final class ContinuousComicEndNavigation {
  public private(set) var alreadyTriggered = false
  public init() {}
  @discardableResult public func onPostScroll(canScrollForward: Bool, availableY: Float,
    userInput: Bool, onNavigatePastEnd: () -> Void) -> Bool {
    guard shouldNavigatePastContinuousEnd(canScrollForward: canScrollForward, availableY: availableY,
      source: userInput ? .UserInput : .SideEffect, alreadyTriggered: alreadyTriggered) else { return false }
    alreadyTriggered = true; onNavigatePastEnd(); return true
  }
}
