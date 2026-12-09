import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public enum ComicPageCurlGestureStartPolicy: Sendable { case StartCurl, YieldToPager }
public func resolveComicPageCurlGestureStartPolicy(
  targetSpreadIndex: Int?, hasCurrentComposite: Bool, hasUnderneathComposite: Bool,
  sheetBounds: ReaderIntRect?, transitionPolicy: ComicPageCurlTransitionPolicy = .UseCurl
) -> ComicPageCurlGestureStartPolicy {
  guard targetSpreadIndex != nil, transitionPolicy != .YieldToPager, hasCurrentComposite,
    hasUnderneathComposite, let sheetBounds, !sheetBounds.isEmpty
  else { return .YieldToPager }
  return .StartCurl
}
@MainActor public func startComicPageCurlInteraction(
  target: PageCurlTarget, currentSpreadIndex: Int, spreadCount: Int,
  readingDirection: ComicReadingDirection, currentComposite: ComicPageCurlComposite?,
  adjacentComposite: ComicPageCurlComposite?, downPosition: ReaderOffset?
) throws -> ComicPageCurlInteraction? {
  guard
    let index = resolveComicPageCurlTargetSpreadIndex(
      currentSpreadIndex: currentSpreadIndex, spreadCount: spreadCount, target: target),
    let current = currentComposite, let adjacent = adjacentComposite,
    let turn = resolvePageCurlTurn(
      currentLayout: current.layout, targetLayout: adjacent.layout,
      readingDirection: readingDirection, target: target)
  else { return nil }
  guard
    resolveComicPageCurlGestureStartPolicy(
      targetSpreadIndex: index, hasCurrentComposite: true, hasUnderneathComposite: true,
      sheetBounds: turn.paperBounds) == .StartCurl
  else { return nil }
  let y =
    downPosition?.y
    ?? (turn.sheet.top + (turn.sheet.bottom - turn.sheet.top) * PageCurlTapGrabFraction)
  return buildComicPageCurlInteraction(
    turn: turn, targetSpreadIndex: index, grab: try turn.grabPoint(touchY: y),
    currentPage: current.image, adjacentPage: adjacent.image)
}
