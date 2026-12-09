import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ContinuousVisiblePosition: Hashable, Sendable, ModelCopying {
  public var pageIndex: Int
  public var offsetRatio: Float
  public init(pageIndex: Int, offsetRatio: Float) {
    self.pageIndex = pageIndex
    self.offsetRatio = offsetRatio
  }
}
public struct ContinuousVisiblePage: Hashable, Sendable, ModelCopying {
  public var index: Int
  public var offset: Int
  public var size: Int
  public init(index: Int, offset: Int, size: Int) {
    self.index = index
    self.offset = offset
    self.size = size
  }
}

public let ContinuousStripEndOffsetRatio: Float = 1
public func continuousReaderVisiblePosition(
  visiblePages: [ContinuousVisiblePage], pageCount: Int, isScrolledToEnd: Bool
) -> ContinuousVisiblePosition? {
  let pages = visiblePages.filter { $0.index >= 0 && $0.index < pageCount }
  if isScrolledToEnd && pages.contains(where: { $0.index == pageCount - 1 }) {
    return .init(pageIndex: pageCount - 1, offsetRatio: ContinuousStripEndOffsetRatio)
  }
  guard let p = pages.first else { return nil }
  let ratio: Float = p.size > 0 ? Float(max(0, -p.offset)) / Float(p.size) : 0
  return .init(
    pageIndex: p.index, offsetRatio: sanitizeComicResumeScrollOffsetRatio(ratio: ratio) ?? 0)
}
@MainActor public final class ContinuousPositionReporter {
  private var scrolledSinceReport = false
  private var lastReported: ContinuousVisiblePosition?
  public init() {}
  public func onFrame(isScrolling: Bool, position: ContinuousVisiblePosition?)
    -> ContinuousVisiblePosition?
  {
    if isScrolling { scrolledSinceReport = true }
    guard scrolledSinceReport, let position else { return nil }
    if !isScrolling { scrolledSinceReport = false }
    if let p = lastReported, p.pageIndex == position.pageIndex,
      abs(p.offsetRatio - position.offsetRatio) < 0.02
    {
      return nil
    }
    lastReported = position
    return position
  }
}
