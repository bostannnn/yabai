import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public enum ComicPageCurlSheetSide: Sendable { case Left, Right }
public enum ComicPageCurlTransitionPolicy: Sendable { case UseCurl, UseViewportCurl, YieldToPager }
public struct ComicPageCurlSheetBounds: Hashable, Sendable, ModelCopying {
  public var bounds: ComicRasterRect
  public var side: ComicPageCurlSheetSide
  public init(bounds: ComicRasterRect, side: ComicPageCurlSheetSide) {
    self.bounds = bounds
    self.side = side
  }
}

public func resolveComicPageCurlOutgoingSheetSide(
  readingDirection: ComicReadingDirection, target: PageCurlTarget
) -> ComicPageCurlSheetSide {
  (target == .Next) == (readingDirection == .ltr) ? .Right : .Left
}
public func resolveComicPageCurlSheetBounds(
  layout: ComicSpreadRasterLayout, readingDirection: ComicReadingDirection, target: PageCurlTarget
) -> ComicPageCurlSheetBounds? {
  guard let canvas = layout.canvasBounds() else { return nil }
  let side = resolveComicPageCurlOutgoingSheetSide(
    readingDirection: readingDirection, target: target)
  let paper =
    layout.pages.count >= 2
    ? (side == .Left ? layout.pages.first : layout.pages.last)?.pageBounds.intersect(other: canvas)
    : layout.singlePagePaperBounds(canvas)
  return paper.map { .init(bounds: $0, side: side) }
}
public func resolveComicPageCurlTransitionPolicy(
  currentLayout: ComicSpreadRasterLayout?, targetLayout: ComicSpreadRasterLayout?,
  readingDirection: ComicReadingDirection, target: PageCurlTarget
) -> ComicPageCurlTransitionPolicy {
  guard let c = currentLayout, let t = targetLayout, !c.pages.isEmpty, !t.pages.isEmpty,
    c.canvasSize == t.canvasSize
  else { return .YieldToPager }
  if (c.pages.count == 1) != (t.pages.count == 1) { return .UseViewportCurl }
  guard
    let cs = resolveComicPageCurlSheetBounds(
      layout: c, readingDirection: readingDirection, target: target),
    let ts = resolveComicPageCurlSheetBounds(
      layout: t, readingDirection: readingDirection, target: target)
  else { return .YieldToPager }
  return cs.bounds.isCompatibleCurlPaperBounds(ts.bounds) ? .UseCurl : .UseViewportCurl
}
public func resolvePageCurlTurn(
  currentLayout: ComicSpreadRasterLayout, targetLayout: ComicSpreadRasterLayout,
  readingDirection: ComicReadingDirection, target: PageCurlTarget
) -> PageCurlTurn? {
  let policy = resolveComicPageCurlTransitionPolicy(
    currentLayout: currentLayout, targetLayout: targetLayout, readingDirection: readingDirection,
    target: target)
  guard policy != .YieldToPager, let canvas = currentLayout.canvasBounds() else { return nil }
  let outward: Float = readingDirection == .rtl ? -1 : 1
  if policy == .UseViewportCurl {
    return buildPageCurlTurn(
      target: target, paperBounds: canvas.toIntRect(), bookBounds: canvas.toIntRect(),
      outward: outward, follow: target == .Next ? .Edge : .Fold, backIsFacingPage: false)
  }
  if currentLayout.pages.count >= 2 {
    guard
      let sheet = resolveComicPageCurlSheetBounds(
        layout: currentLayout, readingDirection: readingDirection, target: target),
      let book = unionOrNull(
        currentLayout.pages.compactMap { $0.pageBounds.intersect(other: canvas) })
    else { return nil }
    return buildPageCurlTurn(
      target: target, paperBounds: sheet.bounds.toIntRect(),
      bookBounds: book.spanningHeightOf(canvas).toIntRect(), outward: sheet.side == .Left ? -1 : 1,
      follow: .Edge, backIsFacingPage: true)
  }
  guard let c = currentLayout.singlePagePaperBounds(canvas),
    let t = targetLayout.singlePagePaperBounds(canvas), let book = unionOrNull([c, t])
  else { return nil }
  let follow: PageCurlFollow = target == .Next ? .Edge : .Fold
  return buildPageCurlTurn(
    target: target, paperBounds: (follow == .Edge ? c : t).toIntRect(),
    bookBounds: book.spanningHeightOf(canvas).toIntRect(), outward: outward, follow: follow,
    backIsFacingPage: false)
}
extension ComicSpreadRasterLayout {
  fileprivate func canvasBounds() -> ComicRasterRect? {
    canvasSize.width > 0 && canvasSize.height > 0
      ? .init(left: 0, top: 0, width: canvasSize.width, height: canvasSize.height) : nil
  }
  fileprivate func singlePagePaperBounds(_ canvas: ComicRasterRect) -> ComicRasterRect? {
    guard pages.count == 1, let p = pages.first else { return nil }
    return p.destinationBounds.intersect(other: p.clipBounds)?.intersect(other: canvas)
      ?? p.pageBounds.intersect(other: canvas)
  }
}
extension ComicRasterRect {
  public func toIntRect() -> ReaderIntRect {
    .init(left: left, top: top, right: right, bottom: bottom)
  }
  fileprivate func spanningHeightOf(_ canvas: ComicRasterRect) -> ComicRasterRect {
    .init(left: left, top: canvas.top, width: width, height: canvas.height)
  }
  fileprivate func isCompatibleCurlPaperBounds(_ other: ComicRasterRect) -> Bool {
    if !hasArea || !other.hasArea { return false }
    let hx = max(2, Float(max(width, other.width)) * 0.06)
    let hy = max(2, Float(max(height, other.height)) * 0.06)
    let a = Float(width) / Float(height)
    let b = Float(other.width) / Float(other.height)
    return Float(abs(width - other.width)) / Float(max(width, other.width, 1)) <= 0.08
      && Float(abs(height - other.height)) / Float(max(height, other.height, 1)) <= 0.08
      && abs(a - b) / max(a, b, 0.0001) <= 0.08 && Float(abs(left - other.left)) <= hx
      && Float(abs(right - other.right)) <= hx && Float(abs(top - other.top)) <= hy
      && Float(abs(bottom - other.bottom)) <= hy
  }
}
private func unionOrNull(_ rects: [ComicRasterRect]) -> ComicRasterRect? {
  guard let l = rects.map(\.left).min(), let t = rects.map(\.top).min(),
    let r = rects.map(\.right).max(), let b = rects.map(\.bottom).max(), r > l, b > t
  else { return nil }
  return .init(left: l, top: t, width: r - l, height: b - t)
}
