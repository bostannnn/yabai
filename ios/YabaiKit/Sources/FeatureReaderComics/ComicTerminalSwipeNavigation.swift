import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let TerminalSwipeMinDistance: Float = 48
@MainActor public final class ComicTerminalSwipeGesture {
  private let readingDirection: ComicReadingDirection
  private let minDistance: Float
  private var horizontalDrag: Float = 0
  private var verticalDrag: Float = 0
  private var sawMultiplePointers = false
  public init(readingDirection: ComicReadingDirection, minDistance: Float) {
    self.readingDirection = readingDirection
    self.minDistance = minDistance
  }
  public func onPointerEvent(pressedPointerCount: Int, drag: ReaderOffset) {
    if pressedPointerCount > 1 { sawMultiplePointers = true }
    horizontalDrag += drag.x
    verticalDrag += drag.y
  }
  public func isForwardSwipeOnRelease() -> Bool {
    !sawMultiplePointers
      && isTerminalForwardSwipe(
        horizontalDrag: horizontalDrag, verticalDrag: verticalDrag,
        readingDirection: readingDirection, minDistance: minDistance)
  }
}
public func isTerminalForwardSwipe(
  horizontalDrag: Float, verticalDrag: Float, readingDirection: ComicReadingDirection,
  minDistance: Float
) -> Bool {
  if abs(horizontalDrag) <= minDistance || abs(horizontalDrag) < abs(verticalDrag) * 1.2 {
    return false
  }
  return readingDirection == .ltr ? horizontalDrag < 0 : horizontalDrag > 0
}
