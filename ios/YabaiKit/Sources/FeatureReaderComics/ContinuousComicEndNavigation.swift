import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let ContinuousReaderEndNavigationThresholdPx: Float = 24
public enum ComicNestedScrollSource: Sendable { case UserInput, SideEffect }
public func shouldNavigatePastContinuousEnd(
  canScrollForward: Bool, availableY: Float, source: ComicNestedScrollSource,
  alreadyTriggered: Bool, thresholdPx: Float = ContinuousReaderEndNavigationThresholdPx
) -> Bool {
  !alreadyTriggered && !canScrollForward && source == .UserInput && availableY < -thresholdPx
}
