import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ComicSettledReadingPosition: Hashable, Sendable, ModelCopying {
  public var pageIndex: Int
  public var resumeAnchorPage: Int
  public var segment: ComicPageSegment?
  public init(pageIndex: Int, resumeAnchorPage: Int, segment: ComicPageSegment?) {
    self.pageIndex = pageIndex
    self.resumeAnchorPage = resumeAnchorPage
    self.segment = segment
  }
}

extension ComicPageSpread {
  public func settledReadingPosition(currentPage: Int, pageCount: Int)
    -> ComicSettledReadingPosition
  {
    let last = max(0, pageCount - 1)
    let visibleLast = pageIndexes.filter { $0 <= last }.max()
    let progress =
      visibleLast == last ? last : pageIndexes.contains(currentPage) ? currentPage : resumePageIndex
    return .init(
      pageIndex: clamped(progress, 0, last), resumeAnchorPage: clamped(resumePageIndex, 0, last),
      segment: resumeSegment)
  }
}
public func completedComicPageIndex(pageCount: Int) -> Int { max(0, pageCount - 1) }

extension ComicsReaderState {
  public var savedScrollOffsetRatio: Float? {
    guard readerMode == .verticalScroll else { return nil }
    return explicitlyFinished ? ContinuousStripEndOffsetRatio : resumeScrollOffsetRatio
  }

  public func isFinished(pageCount: Int) -> Bool {
    explicitlyFinished || isComicProgressFinished(
      pageIndex: currentPage, pageCount: pageCount, segment: resumeSegment,
      readingDirection: readingDirection, readerMode: readerMode, scrollOffsetRatio: resumeScrollOffsetRatio)
  }
}
