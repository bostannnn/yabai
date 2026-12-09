import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public struct ComicReaderInitialPosition: Hashable, Sendable, ModelCopying {
  public var page: Int
  public var resumeAnchorPage: Int?
  public var resumeSegment: ComicPageSegment?
  public var resumeScrollOffsetRatio: Float?
  public init(
    page: Int, resumeAnchorPage: Int?, resumeSegment: ComicPageSegment?,
    resumeScrollOffsetRatio: Float?
  ) {
    self.page = page
    self.resumeAnchorPage = resumeAnchorPage
    self.resumeSegment = resumeSegment
    self.resumeScrollOffsetRatio = resumeScrollOffsetRatio
  }
}

public func shouldRestoreComicReaderPosition(openMode: ReaderOpenMode) -> Bool {
  openMode == .Default
}
public func resolveComicReaderInitialPosition(
  openMode: ReaderOpenMode, savedPage: Int?, savedResumeAnchorPage: Int?,
  savedResumeSegment: ComicPageSegment?, savedResumeScrollOffsetRatio: Float?, lastPageIndex: Int
) throws -> ComicReaderInitialPosition {
  if !shouldRestoreComicReaderPosition(openMode: openMode) {
    return .init(page: 0, resumeAnchorPage: 0, resumeSegment: nil, resumeScrollOffsetRatio: nil)
  }
  if lastPageIndex < 0 && (savedPage != nil || savedResumeAnchorPage != nil) {
    throw ReaderGeometryError.invalidBounds
  }
  return .init(
    page: savedPage.map { clamped($0, 0, lastPageIndex) } ?? 0,
    resumeAnchorPage: savedResumeAnchorPage.map { clamped($0, 0, lastPageIndex) },
    resumeSegment: savedResumeSegment, resumeScrollOffsetRatio: savedResumeScrollOffsetRatio)
}
