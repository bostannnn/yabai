import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public enum ComicPageCurlUnavailableReason: Sendable {
  case PageTurnStyleNotCurl, ReaderModeNotPaged, UnsupportedApi, Zoomed, InvalidContainerSize,
    MissingCurrentComposite, MissingAdjacentComposite
}
public struct ComicPageCurlAvailability: Hashable, Sendable, ModelCopying {
  public var isAvailable: Bool
  public var reason: ComicPageCurlUnavailableReason?
  public init(isAvailable: Bool, reason: ComicPageCurlUnavailableReason?) {
    self.isAvailable = isAvailable
    self.reason = reason
  }
}

@MainActor public func resolveComicPageCurlAvailability(
  pageTurnStyle: PageTurnStyle, readerMode: ComicReaderMode, shaderSupported: Bool? = nil,
  isCurrentPageZoomed: Bool, hasCurrentComposite: Bool, hasAdjacentComposite: Bool,
  containerSize: ReaderIntSize? = nil
) -> ComicPageCurlAvailability {
  let reason: ComicPageCurlUnavailableReason?
  if pageTurnStyle != .Curl {
    reason = .PageTurnStyleNotCurl
  } else if readerMode != .paged {
    reason = .ReaderModeNotPaged
  } else if !(shaderSupported ?? isPageCurlShaderSupported()) {
    reason = .UnsupportedApi
  } else if isCurrentPageZoomed {
    reason = .Zoomed
  } else if let s = containerSize, s.width <= 0 || s.height <= 0 {
    reason = .InvalidContainerSize
  } else if !hasCurrentComposite {
    reason = .MissingCurrentComposite
  } else if !hasAdjacentComposite {
    reason = .MissingAdjacentComposite
  } else {
    reason = nil
  }
  return .init(isAvailable: reason == nil, reason: reason)
}
@MainActor public func shouldUseComicPageCurlPagerLayer(
  pageTurnStyle: PageTurnStyle, readerMode: ComicReaderMode = .paged, shaderSupported: Bool? = nil
) -> Bool {
  pageTurnStyle == .Curl && readerMode == .paged && (shaderSupported ?? isPageCurlShaderSupported())
}
public func resolveComicPageCurlTargetSpreadIndex(
  currentSpreadIndex: Int, spreadCount: Int, target: PageCurlTarget
) -> Int? {
  if spreadCount <= 0 || currentSpreadIndex < 0 || currentSpreadIndex >= spreadCount { return nil }
  let index = currentSpreadIndex + (target == .Next ? 1 : -1)
  return index >= 0 && index < spreadCount ? index : nil
}
public func resolveComicPageCurlTargetSpreadIndex(
  horizontalDrag: Float, readingDirection: ComicReadingDirection, touchSlop: Float,
  currentSpreadIndex: Int, spreadCount: Int
) -> Int? {
  guard
    let target = resolvePageCurlTarget(
      horizontalDrag: horizontalDrag, rightToLeft: readingDirection == .rtl, touchSlop: touchSlop)
  else { return nil }
  return resolveComicPageCurlTargetSpreadIndex(
    currentSpreadIndex: currentSpreadIndex, spreadCount: spreadCount, target: target)
}
