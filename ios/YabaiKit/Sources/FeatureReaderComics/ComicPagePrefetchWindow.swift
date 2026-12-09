import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ComicPagePrefetchWindow: Hashable, Sendable {
  public let forwardCount: Int
  public let backwardCount: Int
  public init(forwardCount: Int = 4, backwardCount: Int = 4) throws {
    guard forwardCount >= 0 else {
      throw ComicReaderError.invalidArgument("forwardCount must be >= 0")
    }
    guard backwardCount >= 0 else {
      throw ComicReaderError.invalidArgument("backwardCount must be >= 0")
    }
    self.forwardCount = forwardCount
    self.backwardCount = backwardCount
  }
  private init(validForward: Int, backward: Int) {
    forwardCount = validForward
    backwardCount = backward
  }
  public static let continuous = Self(validForward: 2, backward: 1)
  public func candidateIndexes(settledPageIndex: Int, pageCount: Int) -> [Int] {
    if pageCount <= 1 { return [] }
    let safe = clamped(settledPageIndex, 0, pageCount - 1)
    return ((0..<forwardCount).map { safe + $0 + 1 } + (0..<backwardCount).map { safe - $0 - 1 })
      .filter { $0 >= 0 && $0 < pageCount }
  }
}
public func continuousReaderPrefetchWindow() -> ComicPagePrefetchWindow { .continuous }
public func continuousReaderContentWidth(maxWidth: Float, maxHeight: Float) -> Float {
  min(max(0, maxWidth - 32), clamped(maxHeight * 0.68, 420, 760))
}
/// Decided iPhone layout: no 16-point side margins. The Android width function stays unchanged.
public func continuousReaderPhoneContentWidth(maxWidth: Float, maxHeight: Float) -> Float {
  min(max(0, maxWidth), clamped(maxHeight * 0.68, 420, 760))
}
public func continuousReaderPlaceholderHeight(contentWidth: Float, metadata: ComicPageMetadata?)
  -> Float?
{
  guard let metadata, metadata.width > 0, metadata.height > 0 else { return nil }
  return contentWidth / metadata.aspectRatio
}
public func continuousReaderFallbackPlaceholderHeight(contentWidth: Float, viewportHeight: Float)
  -> Float
{ max(contentWidth * 1.4, viewportHeight * 0.85, 320) }
