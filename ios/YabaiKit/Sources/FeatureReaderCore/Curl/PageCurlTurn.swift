import CoreModel
import Foundation

public enum PageCurlFollow: String, Hashable, Sendable { case Edge, Fold }
public struct PageCurlTurn: Hashable, Sendable {
  public var target: PageCurlTarget
  public var sheet: PageCurlSheet
  public var paperBounds: ReaderIntRect
  public var bookBounds: ReaderIntRect
  public var follow: PageCurlFollow
  public var backIsFacingPage: Bool
  public init(
    target: PageCurlTarget, sheet: PageCurlSheet, paperBounds: ReaderIntRect,
    bookBounds: ReaderIntRect,
    follow: PageCurlFollow, backIsFacingPage: Bool
  ) {
    self.target = target
    self.sheet = sheet
    self.paperBounds = paperBounds
    self.bookBounds = bookBounds
    self.follow = follow
    self.backIsFacingPage = backIsFacingPage
  }
  public var sheetIsAdjacentPage: Bool { follow == .Fold }
  private var maxRadius: Float { sheet.width * DefaultPageCurlMaxRadiusFraction }
  public func grabPoint(touchY: Float) throws -> ReaderOffset { try sheet.grabPoint(y: touchY) }
  public func restingEdge(grab: ReaderOffset) -> ReaderOffset {
    follow == .Edge ? grab : sheet.turnedPoint(grab: grab)
  }
  public func committedEdge(grab: ReaderOffset) -> ReaderOffset {
    follow == .Edge ? sheet.turnedPoint(grab: grab) : grab
  }
  public func edgeForFinger(grab: ReaderOffset, start: ReaderOffset, finger: ReaderOffset)
    -> ReaderOffset
  {
    let travel = max((finger.x - start.x) * towardCommit, 0)
    let edge: ReaderOffset
    switch follow {
    case .Edge:
      let lead = grab - start
      edge = finger + lead * catchUpRemaining(travel: travel, distance: lead.getDistance())
    case .Fold:
      let lead = sheet.hingeX - start.x
      let rollEdgeX = finger.x + lead * catchUpRemaining(travel: travel, distance: abs(lead))
      let foldFromSpine = foldForRollEdge((rollEdgeX - sheet.hingeX) * sheet.outward)
      let fold = ReaderOffset(
        x: sheet.hingeX + sheet.outward * foldFromSpine, y: grab.y + finger.y - start.y)
      edge = ReaderOffset(x: 2 * fold.x - grab.x, y: 2 * fold.y - grab.y)
    }
    return clampPageCurlEdge(sheet: sheet, grab: grab, edge: edge)
  }
  public func automaticTurnEdge(grab: ReaderOffset, fraction: Float) -> ReaderOffset {
    let start = restingEdge(grab: grab)
    let end = committedEdge(grab: grab)
    let t = clamped(fraction, 0, 1)
    let lift = cornerLiftSlope(grab) * sheet.width * sin(Float.pi * t)
    return clampPageCurlEdge(
      sheet: sheet, grab: grab,
      edge: ReaderOffset(
        x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t - lift))
  }
  public func commitProgress(grab: ReaderOffset, edge: ReaderOffset) -> Float {
    let turned = sheet.turnFraction(grab: grab, edge: edge)
    return follow == .Edge ? turned : 1 - turned
  }
  public func commitVelocity(horizontalVelocity: Float) -> Float {
    if sheet.width <= 0 { return 0 }
    return horizontalVelocity * towardCommit / sheet.width
  }
  private var towardCommit: Float { follow == .Edge ? -sheet.outward : sheet.outward }
  public func settleDurationMillis(from: ReaderOffset, to: ReaderOffset) -> Int {
    if sheet.width <= 0 { return 140 }
    let remaining = clamped(abs(to.x - from.x) / (2 * sheet.width), 0, 1)
    // Kotlin Float.toInt returns zero for NaN.
    return 140 + (remaining.isNaN ? 0 : Int(remaining * 220))
  }
  private func foldForRollEdge(_ rollEdge: Float) -> Float {
    let edge = max(rollEdge, 0)
    let halfPi = Float(Double.pi / 2)
    let fold = edge < maxRadius ? edge * halfPi : edge + (halfPi - 1) * maxRadius
    return min(fold, sheet.width)
  }
  private func cornerLiftSlope(_ grab: ReaderOffset) -> Float {
    let halfHeight = (sheet.bottom - sheet.top) / 2
    if halfHeight <= 0 { return 0 }
    let fromCenter = (grab.y - (sheet.top + halfHeight)) / halfHeight
    return 0.22 * clamped(fromCenter, -1, 1)
  }
}
public func buildPageCurlTurn(
  target: PageCurlTarget, paperBounds: ReaderIntRect, bookBounds: ReaderIntRect,
  outward: Float, follow: PageCurlFollow, backIsFacingPage: Bool
) -> PageCurlTurn? {
  if paperBounds.width <= 0 || paperBounds.height <= 0 || bookBounds.width <= 0
    || bookBounds.height <= 0
  {
    return nil
  }
  return PageCurlTurn(
    target: target,
    sheet: .init(
      hingeX: Float(outward > 0 ? paperBounds.left : paperBounds.right),
      top: Float(paperBounds.top),
      bottom: Float(paperBounds.bottom), width: Float(paperBounds.width), outward: outward),
    paperBounds: paperBounds, bookBounds: bookBounds, follow: follow,
    backIsFacingPage: backIsFacingPage)
}
public func shouldCommitPageCurl(
  progress: Float, velocity: Float = 0, progressThreshold: Float = 0.25,
  velocityThreshold: Float = 1
) -> Bool {
  if velocity > velocityThreshold { return true }
  if velocity < -velocityThreshold { return false }
  return progress > progressThreshold
}
public let PageCurlTapGrabFraction: Float = 0.82
public let PageCurlTapTurnDurationMillis = 380
private func catchUpRemaining(travel: Float, distance: Float) -> Float {
  if distance <= 0 { return 0 }
  return 1 - clamped(travel / distance, 0, 1)
}
