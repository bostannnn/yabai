import CoreModel
import FeatureReaderPreferences

public func orientReaderProgress(progress: Float, readingDirection: ComicReadingDirection) -> Float
{
  let p = clamped(progress, 0, 1)
  return readingDirection == .ltr ? p : 1 - p
}
public struct ReaderProgressFillRange: Hashable, Sendable {
  public var startFraction: Float
  public var endFraction: Float
  public init(startFraction: Float, endFraction: Float) {
    self.startFraction = startFraction
    self.endFraction = endFraction
  }
}
public func resolveReaderProgressFillRange(progress: Float, readingDirection: ComicReadingDirection)
  -> ReaderProgressFillRange
{
  let visual = orientReaderProgress(progress: progress, readingDirection: readingDirection)
  return readingDirection == .ltr
    ? .init(startFraction: 0, endFraction: visual) : .init(startFraction: visual, endFraction: 1)
}
public func resolveReaderProgressSelection(
  horizontalFraction: Float, readingDirection: ComicReadingDirection
) -> Float {
  orientReaderProgress(progress: horizontalFraction, readingDirection: readingDirection)
}
