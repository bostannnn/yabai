import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public enum ReaderTapAction: Sendable { case Previous, Next, ToggleOverlay }
public func resolveReaderTapAction(
  tapX: Float, containerWidth: Float, maxZoneWidth: Float, readingDirection: ComicReadingDirection,
  isZoomed: Bool
) -> ReaderTapAction {
  if containerWidth <= 0 || isZoomed { return .ToggleOverlay }
  switch readerTapSide(tapX: tapX, width: containerWidth, maxZoneWidth: maxZoneWidth) {
  case .Left: return readingDirection == .rtl ? .Next : .Previous
  case .Right: return readingDirection == .rtl ? .Previous : .Next
  case .Middle: return .ToggleOverlay
  }
}
